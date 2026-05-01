import AppKit
import SceneKit
import Metal

// MARK: - Frame3DRenderer
// Renders device frames using USDZ models loaded from Resources/.

class Frame3DRenderer {

    // SCNRenderer must always be used on the same thread it was created on.
    // A dedicated serial queue owns both the renderer instance and all snapshot calls.
    private let renderQueue = DispatchQueue(label: "com.storeart.scnrender", qos: .userInitiated)
    private var _renderer: SCNRenderer?

    // Centered+scaled device nodes keyed by modelName
    private var nodeCache: [String: SCNNode] = [:]

    private func getRenderer() -> SCNRenderer {
        if let r = _renderer { return r }
        let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        r.autoenablesDefaultLighting = false
        _renderer = r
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
        renderQueue.sync {
            let r = getRenderer()
            let scene = buildScene(modelName: modelName, screenImage: screenImage,
                                   tiltAngle: tiltAngle, elevationAngle: elevationAngle,
                                   rollAngle: rollAngle)
            r.scene = scene
            return r.snapshot(atTime: 0, with: size, antialiasingMode: antialiasingMode)
        }
    }

    // MARK: - Scene assembly

    private func buildScene(
        modelName: String,
        screenImage: NSImage?,
        tiltAngle: Double,
        elevationAngle: Double,
        rollAngle: Double
    ) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = NSColor.clear

        if let deviceNode = cachedDeviceNode(modelName: modelName) {
            let workingNode = deviceNode.clone()
            if let img = screenImage {
                applyScreenTexture(img, to: workingNode,
                                   entry: ConfigStore.shared.deviceEntry(forModelName: modelName))
            }

            let rotationNode = SCNNode()
            let tiltRad = Float(tiltAngle  * .pi / 180)
            let elevRad = Float(elevationAngle * .pi / 180)
            let rollRad = Float(rollAngle  * .pi / 180)
            rotationNode.eulerAngles = SCNVector3(-elevRad, tiltRad, rollRad)
            rotationNode.addChildNode(workingNode)
            scene.rootNode.addChildNode(rotationNode)
        } else {
            // Placeholder box when USDZ is unavailable
            let box = SCNBox(width: 1, height: 2, length: 0.1, chamferRadius: 0.1)
            box.firstMaterial = makeMaterial(diffuse: NSColor.darkGray, roughness: 0.5, metalness: 0.3)
            let placeholder = SCNNode(geometry: box)
            let tiltRad = Float(tiltAngle  * .pi / 180)
            let elevRad = Float(elevationAngle * .pi / 180)
            let rollRad = Float(rollAngle  * .pi / 180)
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

    // MARK: - USDZ node cache

    private func cachedDeviceNode(modelName: String) -> SCNNode? {
        if let cached = nodeCache[modelName] { return cached }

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

        // Auto-scale to ~2.0 units tall
        let (bMin, bMax) = contentNode.boundingBox
        let modelHeight = Float(bMax.y - bMin.y)
        let modelWidth  = Float(bMax.x - bMin.x)
        let maxDim = max(max(modelHeight, modelWidth), 0.001)
        let scale = Float(2.0) / maxDim
        contentNode.scale = SCNVector3(scale, scale, scale)

        // Center
        let cx = (Float(bMin.x) + Float(bMax.x)) / 2 * scale
        let cy = (Float(bMin.y) + Float(bMax.y)) / 2 * scale
        let cz = (Float(bMin.z) + Float(bMax.z)) / 2 * scale
        contentNode.position = SCNVector3(-cx, -cy, -cz)

        nodeCache[modelName] = contentNode
        return contentNode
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
        light.intensity = 1000
        light.castsShadow = true
        light.shadowRadius = 4
        light.shadowSampleCount = 16
        light.color = NSColor(white: 1.0, alpha: 1)
        let node = SCNNode()
        node.light = light
        node.position = SCNVector3(3, 4, 5)
        node.look(at: SCNVector3(0, 0, 0))
        return node
    }

    private func makeFillLight() -> SCNNode {
        let light = SCNLight()
        light.type = .directional
        light.intensity = 300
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
        light.intensity = 200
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
