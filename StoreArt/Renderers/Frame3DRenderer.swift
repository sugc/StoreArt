import AppKit
import SceneKit
import Metal

// MARK: - Frame3DRenderer
// Two independent SCNRenderer instances so fast (.none) renders never queue behind quality renders.

class Frame3DRenderer {

    // Quality renderer: MSAA + 2x supersampling, lower GCD priority
    private let renderQueue = DispatchQueue(label: "com.storeart.scnrender", qos: .userInitiated)
    private var _renderer: SCNRenderer?
    private var nodeCache: [String: SCNNode] = [:]  // owned by renderQueue

    // Fast renderer: no AA, no supersampling; separate queue so it never waits on quality renders
    private let fastRenderQueue = DispatchQueue(label: "com.storeart.scnrender.fast", qos: .userInteractive)
    private var _fastRenderer: SCNRenderer?
    private var fastNodeCache: [String: SCNNode] = [:]  // owned by fastRenderQueue

    private func getRenderer() -> SCNRenderer {
        if let r = _renderer { return r }
        let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        r.autoenablesDefaultLighting = false
        _renderer = r
        return r
    }

    private func getFastRenderer() -> SCNRenderer {
        if let r = _fastRenderer { return r }
        let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        r.autoenablesDefaultLighting = false
        _fastRenderer = r
        return r
    }

    // MARK: - Main render

    func render(
        modelName: String,
        screenImage: NSImage?,
        tiltAngle: Double,
        elevationAngle: Double,
        rollAngle: Double,
        size: CGSize,
        antialiasingMode: SCNAntialiasingMode = .multisampling4X
    ) -> NSImage {
        if antialiasingMode == .none {
            // Fast path: dedicated renderer + queue, no supersampling
            return fastRenderQueue.sync {
                if fastNodeCache[modelName] == nil {
                    fastNodeCache[modelName] = loadDeviceNode(modelName: modelName)
                }
                let scene = buildScene(
                    cachedNode: fastNodeCache[modelName],
                    modelName: modelName, screenImage: screenImage,
                    tiltAngle: tiltAngle, elevationAngle: elevationAngle, rollAngle: rollAngle
                )
                getFastRenderer().scene = scene
                return getFastRenderer().snapshot(atTime: 0, with: size, antialiasingMode: .none)
            }
        } else {
            // Quality path: 2x supersampling + MSAA
            return renderQueue.sync {
                if nodeCache[modelName] == nil {
                    nodeCache[modelName] = loadDeviceNode(modelName: modelName)
                }
                let scene = buildScene(
                    cachedNode: nodeCache[modelName],
                    modelName: modelName, screenImage: screenImage,
                    tiltAngle: tiltAngle, elevationAngle: elevationAngle, rollAngle: rollAngle
                )
                let r = getRenderer()
                r.scene = scene
                let maxDim = max(size.width, size.height)
                let superscale: CGFloat = maxDim < 1200 ? 2.0 : 1.0
                let renderSize = CGSize(width: size.width * superscale, height: size.height * superscale)
                let snapshot = r.snapshot(atTime: 0, with: renderSize, antialiasingMode: antialiasingMode)
                guard superscale > 1.0 else { return snapshot }
                let result = NSImage(size: size)
                result.lockFocus()
                NSGraphicsContext.current?.imageInterpolation = .high
                snapshot.draw(in: NSRect(origin: .zero, size: size))
                result.unlockFocus()
                return result
            }
        }
    }

    // MARK: - Scene assembly

    private func buildScene(
        cachedNode: SCNNode?,
        modelName: String,
        screenImage: NSImage?,
        tiltAngle: Double,
        elevationAngle: Double,
        rollAngle: Double
    ) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = NSColor.clear

        // Studio IBL: soft neutral environment prevents hard specular at any rotation angle.
        // Directional lights still provide shape/depth; env handles ambient fill.
        scene.lightingEnvironment.contents = makeStudioEnvironment()
        scene.lightingEnvironment.intensity = 1.2

        if let deviceNode = cachedNode {
            let workingNode = deviceNode.clone()
            if let img = screenImage {
                applyScreenTexture(img, to: workingNode,
                                   entry: ConfigStore.shared.deviceEntry(forModelName: modelName))
            }
            let rotationNode = SCNNode()
            let tiltRad = Float(tiltAngle  * .pi / 180)
            let elevRad  = Float(elevationAngle * .pi / 180)
            let rollRad  = Float(rollAngle  * .pi / 180)
            rotationNode.eulerAngles = SCNVector3(-elevRad, tiltRad, rollRad)
            rotationNode.addChildNode(workingNode)
            scene.rootNode.addChildNode(rotationNode)
        } else {
            let box = SCNBox(width: 1, height: 2, length: 0.1, chamferRadius: 0.1)
            box.firstMaterial = makeMaterial(diffuse: NSColor.darkGray, roughness: 0.5, metalness: 0.3)
            let placeholder = SCNNode(geometry: box)
            let tiltRad = Float(tiltAngle  * .pi / 180)
            let elevRad  = Float(elevationAngle * .pi / 180)
            let rollRad  = Float(rollAngle  * .pi / 180)
            placeholder.eulerAngles = SCNVector3(-elevRad, tiltRad, rollRad)
            scene.rootNode.addChildNode(placeholder)
        }

        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.fieldOfView = 35
        cameraNode.position = SCNVector3(0, 0, 6)
        scene.rootNode.addChildNode(cameraNode)

        scene.rootNode.addChildNode(makeKeyLight())
        scene.rootNode.addChildNode(makeFillLight())
        scene.rootNode.addChildNode(makeRimLight())
        return scene
    }

    // MARK: - Device node loading (called inside a render queue's sync block)

    private func loadDeviceNode(modelName: String) -> SCNNode? {
        guard let entry = ConfigStore.shared.deviceEntry(forModelName: modelName),
              let url = entry.usdzURL,
              let usdzScene = try? SCNScene(url: url,
                  options: [SCNSceneSource.LoadingOption.checkConsistency: false])
        else { return nil }

        let contentNode = SCNNode()
        for child in usdzScene.rootNode.childNodes {
            contentNode.addChildNode(child.clone())
        }
        guard !contentNode.childNodes.isEmpty else { return nil }

        let (bMin, bMax) = contentNode.boundingBox
        let modelHeight = Float(bMax.y - bMin.y)
        let modelWidth  = Float(bMax.x - bMin.x)
        let maxDim = max(max(modelHeight, modelWidth), 0.001)
        let scale = Float(2.0) / maxDim
        contentNode.scale = SCNVector3(scale, scale, scale)

        let cx = (Float(bMin.x) + Float(bMax.x)) / 2 * scale
        let cy = (Float(bMin.y) + Float(bMax.y)) / 2 * scale
        let cz = (Float(bMin.z) + Float(bMax.z)) / 2 * scale
        contentNode.position = SCNVector3(-cx, -cy, -cz)

        // Clamp scalar PBR roughness so metallic surfaces don't become mirror-like
        softenSpecular(in: contentNode)
        return contentNode
    }

    // MARK: - Studio environment

    // Equirectangular gradient simulating a neutral photo-studio backdrop:
    // bright overhead area, dark floor — gives smooth reflections without hard hotspots.
    private func makeStudioEnvironment() -> NSImage {
        let w = 512, h = 256
        let image = NSImage(size: CGSize(width: w, height: h))
        image.lockFocus()
        defer { image.unlockFocus() }
        guard let ctx = NSGraphicsContext.current?.cgContext else { return image }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        // Top (sky/overhead): light warm-white  →  bottom (floor): near-black
        let colors = [NSColor(white: 0.88, alpha: 1).cgColor,
                      NSColor(white: 0.55, alpha: 1).cgColor,
                      NSColor(white: 0.08, alpha: 1).cgColor] as CFArray
        let stops: [CGFloat] = [0, 0.45, 1.0]
        guard let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: stops)
        else { return image }
        ctx.drawLinearGradient(gradient,
                               start: CGPoint(x: 0, y: CGFloat(h)),
                               end:   CGPoint(x: 0, y: 0),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        return image
    }

    // Clamp scalar roughness on PBR materials so they don't produce mirror-like glare.
    // Texture-based roughness is left intact; the IBL environment handles those cases.
    private func softenSpecular(in node: SCNNode) {
        node.enumerateChildNodes { child, _ in
            guard let geo = child.geometry else { return }
            for mat in geo.materials {
                guard mat.lightingModel == .physicallyBased else { continue }
                guard mat.name?.contains("ScreenImage") != true else { continue }
                if let n = mat.roughness.contents as? NSNumber {
                    let clamped = max(CGFloat(truncating: n), 0.28)
                    if clamped != CGFloat(truncating: n) { mat.roughness.contents = clamped }
                } else if mat.roughness.contents == nil {
                    mat.roughness.contents = CGFloat(0.28)
                }
            }
        }
    }

    // MARK: - Screen texture

    private func applyScreenTexture(_ image: NSImage, to root: SCNNode, entry: DeviceModelEntry?) {
        let flippedImage: NSImage
        if entry?.shouldFlip == true {
            flippedImage = flipImageVertically(image)
        } else {
            flippedImage = image
        }

        root.enumerateChildNodes { node, stop in
            guard let geo = node.geometry else { return }
            for (i, mat) in geo.materials.enumerated() {
                guard mat.name?.contains("ScreenImage") == true else { continue }
                let geoCopy = geo.copy() as! SCNGeometry
                let matCopy = mat.copy() as! SCNMaterial
                matCopy.diffuse.contents = flippedImage
                matCopy.emission.contents = flippedImage
                matCopy.emission.intensity = 0.6
                matCopy.lightingModel = .constant
                var mats = geoCopy.materials
                mats[i] = matCopy
                geoCopy.materials = mats
                node.geometry = geoCopy
                stop.pointee = true
                return
            }
        }
    }

    private func flipImageVertically(_ image: NSImage) -> NSImage {
        let size = image.size
        let flipped = NSImage(size: size)
        flipped.lockFocus()
        let transform = NSAffineTransform()
        transform.translateX(by: 0, yBy: size.height)
        transform.scaleX(by: 1, yBy: -1)
        transform.concat()
        image.draw(in: NSRect(origin: .zero, size: size))
        flipped.unlockFocus()
        return flipped
    }

    // MARK: - Lights

    private func makeKeyLight() -> SCNNode {
        let light = SCNLight()
        light.type = .directional
        light.intensity = 500         // reduced: IBL now handles ambient fill
        light.castsShadow = false     // no value on transparent background
        light.color = NSColor(white: 1.0, alpha: 1)
        let node = SCNNode()
        node.light = light
        node.position = SCNVector3(1, 6, 3)   // more overhead → less camera-facing specular
        node.look(at: SCNVector3(0, 0, 0))
        return node
    }

    private func makeFillLight() -> SCNNode {
        let light = SCNLight()
        light.type = .directional
        light.intensity = 150
        light.color = NSColor(red: 0.8, green: 0.85, blue: 1.0, alpha: 1)
        let node = SCNNode()
        node.light = light
        node.position = SCNVector3(-3, 0, 3)
        node.look(at: SCNVector3(0, 0, 0))
        return node
    }

    private func makeRimLight() -> SCNNode {
        let light = SCNLight()
        light.type = .directional
        light.intensity = 80
        light.color = NSColor(white: 0.9, alpha: 1)
        let node = SCNNode()
        node.light = light
        node.position = SCNVector3(0, -3, -2)
        node.look(at: SCNVector3(0, 0, 0))
        return node
    }

    private func makeMaterial(diffuse: Any, roughness: CGFloat, metalness: CGFloat) -> SCNMaterial {
        let mat = SCNMaterial()
        mat.lightingModel = .physicallyBased
        mat.diffuse.contents = diffuse
        mat.roughness.contents = roughness
        mat.metalness.contents = metalness
        return mat
    }
}
