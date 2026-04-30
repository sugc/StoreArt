import AppKit
import SceneKit

// MARK: - Frame3DRenderer
// Uses SceneKit to render a photorealistic 3D device frame and captures it as NSImage.

class Frame3DRenderer {

    private lazy var renderer: SCNRenderer = {
        let r = SCNRenderer(device: nil, options: nil)
        r.autoenablesDefaultLighting = false
        return r
    }()

    // Renders a 3D device frame at `size` pixels and returns NSImage.
    func render(
        model: DeviceModel,
        color: FrameColor,
        screenImage: NSImage?,
        tiltAngle: Double,
        elevationAngle: Double,
        size: CGSize
    ) -> NSImage {
        let scene = buildScene(model: model, color: color, screenImage: screenImage,
                               tiltAngle: tiltAngle, elevationAngle: elevationAngle)
        renderer.scene = scene

        let snapshot = renderer.snapshot(
            atTime: 0,
            with: size,
            antialiasingMode: .multisampling4X
        )
        return snapshot
    }

    // MARK: - Scene construction

    private func buildScene(
        model: DeviceModel,
        color: FrameColor,
        screenImage: NSImage?,
        tiltAngle: Double,
        elevationAngle: Double
    ) -> SCNScene {
        let scene = SCNScene()

        // Camera
        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.fieldOfView = 35
        cameraNode.camera?.usesOrthographicProjection = false
        cameraNode.position = SCNVector3(0, 0, 6)
        scene.rootNode.addChildNode(cameraNode)

        // Lights
        scene.rootNode.addChildNode(makeKeyLight())
        scene.rootNode.addChildNode(makeFillLight())
        scene.rootNode.addChildNode(makeRimLight())

        // Device node
        let deviceNode = makeDeviceNode(model: model, color: color, screenImage: screenImage)

        // Apply tilt / elevation rotation
        let tiltRad = Float(tiltAngle * .pi / 180)
        let elevRad = Float(elevationAngle * .pi / 180)
        deviceNode.eulerAngles = SCNVector3(-elevRad, tiltRad, 0)

        scene.rootNode.addChildNode(deviceNode)

        // Transparent background for compositing
        scene.background.contents = NSColor.clear

        return scene
    }

    // MARK: - Device geometry

    private func makeDeviceNode(
        model: DeviceModel,
        color: FrameColor,
        screenImage: NSImage?
    ) -> SCNNode {
        let geo = model.geometry
        let colors = model.bodyColor(for: color)

        // Aspect ratio: portrait ~0.46, landscape ~2.2 etc.
        let isPortrait = model.isPortrait
        let bodyW: Float = isPortrait ? 1.0 : 2.2
        let bodyH: Float = isPortrait ? 2.0 : 1.0
        let bodyD: Float = 0.08

        let deviceNode = SCNNode()

        // Body
        let body = SCNBox(width: CGFloat(bodyW), height: CGFloat(bodyH), length: CGFloat(bodyD), chamferRadius: CGFloat(bodyW) * geo.cornerRadius)
        body.firstMaterial = makeMaterial(diffuse: NSColor(cgColor: colors.body)!, roughness: 0.2, metalness: 0.8)
        let bodyNode = SCNNode(geometry: body)
        deviceNode.addChildNode(bodyNode)

        // Screen (slightly extruded from front face)
        let sideInset = Float(geo.sideBezel) * bodyW
        let topInset = Float(geo.bezelInset) * bodyH
        let botInset = Float(geo.bottomBezel) * bodyH
        let screenW = bodyW - 2 * sideInset
        let screenH = bodyH - topInset - botInset
        let screenX = Float(0)
        let screenY = (botInset - topInset) / 2

        let screen = SCNPlane(width: CGFloat(screenW), height: CGFloat(screenH))
        if let img = screenImage {
            screen.firstMaterial = makeMaterial(diffuse: img, roughness: 0.05, metalness: 0)
        } else {
            screen.firstMaterial = makeMaterial(diffuse: NSColor.black, roughness: 0.05, metalness: 0)
        }
        screen.firstMaterial?.emission.contents = screenImage ?? NSColor(white: 0.05, alpha: 1)
        screen.firstMaterial?.emission.intensity = 0.3
        let screenNode = SCNNode(geometry: screen)
        screenNode.position = SCNVector3(screenX, screenY, bodyD / 2 + 0.001)
        deviceNode.addChildNode(screenNode)

        // Dynamic Island / Notch / Punch-hole overlay
        addFrontCameraFeature(geo: geo, bodyW: bodyW, bodyH: bodyH, bodyD: bodyD,
                               topInset: topInset, deviceNode: deviceNode)

        // Side buttons
        addSideButtons(geo: geo, bodyW: bodyW, bodyH: bodyH, bodyD: bodyD,
                       colors: colors, deviceNode: deviceNode)

        // Home button
        if geo.hasHomeButton {
            addHomeButton(bodyW: bodyW, bodyH: bodyH, bodyD: bodyD,
                          botInset: botInset, colors: colors, deviceNode: deviceNode)
        }

        return deviceNode
    }

    // MARK: - Front camera features

    private func addFrontCameraFeature(
        geo: DeviceGeometry,
        bodyW: Float, bodyH: Float, bodyD: Float,
        topInset: Float,
        deviceNode: SCNNode
    ) {
        let z = bodyD / 2 + 0.002

        switch geo.notchStyle {
        case .none: break

        case .dynamicIsland(let wFrac, let hFrac):
            let iw = Float(wFrac) * bodyW
            let ih = Float(hFrac) * bodyH
            let iy = bodyH / 2 - topInset / 2
            let island = SCNBox(width: CGFloat(iw), height: CGFloat(ih), length: 0.005, chamferRadius: CGFloat(ih) * 0.5)
            island.firstMaterial = makeMaterial(diffuse: NSColor.black, roughness: 0.1, metalness: 0)
            let node = SCNNode(geometry: island)
            node.position = SCNVector3(0, iy, z)
            deviceNode.addChildNode(node)

        case .notch(let wFrac, let hFrac):
            let nw = Float(wFrac) * bodyW
            let nh = Float(hFrac) * bodyH
            let ny = bodyH / 2 - nh / 2
            let notch = SCNBox(width: CGFloat(nw), height: CGFloat(nh), length: 0.005, chamferRadius: 0.02)
            notch.firstMaterial = makeMaterial(diffuse: NSColor(white: 0.12, alpha: 1), roughness: 0.2, metalness: 0.5)
            let node = SCNNode(geometry: notch)
            node.position = SCNVector3(0, ny, z)
            deviceNode.addChildNode(node)

        case .punchHole(let frac):
            let r = Float(frac) * bodyW * 0.5
            let py = bodyH / 2 - topInset / 2
            let hole = SCNCylinder(radius: CGFloat(r), height: 0.005)
            hole.firstMaterial = makeMaterial(diffuse: NSColor.black, roughness: 0.1, metalness: 0)
            let node = SCNNode(geometry: hole)
            node.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)
            node.position = SCNVector3(0, py, z)
            deviceNode.addChildNode(node)
        }
    }

    // MARK: - Side buttons

    private func addSideButtons(
        geo: DeviceGeometry,
        bodyW: Float, bodyH: Float, bodyD: Float,
        colors: (body: CGColor, screen: CGColor, highlight: CGColor),
        deviceNode: SCNNode
    ) {
        let btnMat = makeMaterial(diffuse: NSColor(cgColor: colors.body)!.blended(withFraction: 0.15, of: .white)!, roughness: 0.3, metalness: 0.9)
        let btnD = bodyD * 1.1

        switch geo.buttonLayout {
        case .iphone:
            let btnW: Float = 0.06
            // Silent switch
            addButton(size: SCNVector3(btnW, 0.1, btnD), pos: SCNVector3(-bodyW / 2 - btnW / 2, bodyH * 0.15, 0), mat: btnMat, deviceNode: deviceNode)
            // Vol +
            addButton(size: SCNVector3(btnW, 0.14, btnD), pos: SCNVector3(-bodyW / 2 - btnW / 2, bodyH * 0.05, 0), mat: btnMat, deviceNode: deviceNode)
            // Vol -
            addButton(size: SCNVector3(btnW, 0.14, btnD), pos: SCNVector3(-bodyW / 2 - btnW / 2, -bodyH * 0.07, 0), mat: btnMat, deviceNode: deviceNode)
            // Power right
            addButton(size: SCNVector3(btnW, 0.18, btnD), pos: SCNVector3(bodyW / 2 + btnW / 2, bodyH * 0.06, 0), mat: btnMat, deviceNode: deviceNode)

        case .android:
            let btnW: Float = 0.06
            addButton(size: SCNVector3(btnW, 0.14, btnD), pos: SCNVector3(bodyW / 2 + btnW / 2, bodyH * 0.10, 0), mat: btnMat, deviceNode: deviceNode)
            addButton(size: SCNVector3(btnW, 0.20, btnD), pos: SCNVector3(bodyW / 2 + btnW / 2, -bodyH * 0.05, 0), mat: btnMat, deviceNode: deviceNode)

        case .ipad:
            let btnW: Float = 0.06
            addButton(size: SCNVector3(btnW, 0.12, btnD), pos: SCNVector3(bodyW / 2 + btnW / 2, bodyH * 0.12, 0), mat: btnMat, deviceNode: deviceNode)
            addButton(size: SCNVector3(btnW, 0.12, btnD), pos: SCNVector3(bodyW / 2 + btnW / 2, -bodyH * 0.02, 0), mat: btnMat, deviceNode: deviceNode)

        case .mac, .none: break
        }
    }

    private func addButton(size: SCNVector3, pos: SCNVector3, mat: SCNMaterial, deviceNode: SCNNode) {
        let box = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y), length: CGFloat(size.z), chamferRadius: 0.02)
        box.firstMaterial = mat
        let node = SCNNode(geometry: box)
        node.position = pos
        deviceNode.addChildNode(node)
    }

    private func addHomeButton(
        bodyW: Float, bodyH: Float, bodyD: Float,
        botInset: Float,
        colors: (body: CGColor, screen: CGColor, highlight: CGColor),
        deviceNode: SCNNode
    ) {
        let r: CGFloat = 0.12
        let ring = SCNTube(innerRadius: r * 0.72, outerRadius: r, height: 0.01)
        ring.firstMaterial = makeMaterial(diffuse: NSColor(white: 0.5, alpha: 1), roughness: 0.2, metalness: 0.7)
        let ringNode = SCNNode(geometry: ring)
        ringNode.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)
        ringNode.position = SCNVector3(0, -bodyH / 2 + botInset / 2, bodyD / 2 + 0.002)
        deviceNode.addChildNode(ringNode)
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

    // MARK: - Material helper

    private func makeMaterial(
        diffuse: Any,
        roughness: CGFloat,
        metalness: CGFloat
    ) -> SCNMaterial {
        let mat = SCNMaterial()
        mat.lightingModel = .physicallyBased
        mat.diffuse.contents = diffuse
        mat.roughness.contents = roughness
        mat.metalness.contents = metalness
        return mat
    }
}
