import AppKit

// MARK: - TemplateController
// Handles template import, export, applying templates with screen images, and batch generation.

class TemplateController {

    private let renderer = CanvasRenderer()

    // MARK: - Import / Export

    func importTemplate(from url: URL) throws -> Template {
        try Template.load(from: url)
    }

    func exportTemplate(_ template: Template, to url: URL) throws {
        try template.save(to: url)
    }

    // MARK: - Apply template
    // Creates canvas list from template, substituting provided screen images.

    func apply(_ template: Template, screenImages: [StoreSize: NSImage]) -> [Canvas] {
        var canvases: [Canvas] = []
        for var canvas in template.canvases {
            // Substitute screen images for device frame elements
            for (idx, wrapper) in canvas.elementWrappers.enumerated() {
                if let frame = wrapper.element as? DeviceFrameElement,
                   let img = screenImages[canvas.storeSize] {
                    // Save image to a temp file so the path can be stored
                    if let path = saveTempImage(img, name: "\(canvas.storeSize.rawValue)_screen.png") {
                        let copy = DeviceFrameElement(deviceModel: frame.deviceModel)
                        copyDeviceFrameProps(from: frame, to: copy)
                        copy.screenImagePath = path
                        canvas.elementWrappers[idx] = CanvasElementWrapper(copy)
                    }
                }
            }
            canvases.append(canvas)
        }
        return canvases
    }

    // MARK: - Batch generate & export

    func generateAll(
        template: Template,
        screenImages: [StoreSize: NSImage],
        outputDir: URL
    ) throws -> [URL] {
        let canvases = apply(template, screenImages: screenImages)
        let templateDir = outputDir
        var results: [URL] = []
        for canvas in canvases {
            let filename = "\(canvas.storeSize.rawValue).png"
            let url = outputDir.appendingPathComponent(filename)
            try renderer.exportPNG(canvas: canvas, size: canvas.storeSize, to: url, templateDir: templateDir)
            results.append(url)
        }
        return results
    }

    // MARK: - Private helpers

    private func saveTempImage(_ image: NSImage, name: String) -> String? {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("StoreArt")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(name)
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return nil }
        try? png.write(to: url)
        return url.path
    }

    private func copyDeviceFrameProps(from src: DeviceFrameElement, to dst: DeviceFrameElement) {
        dst.id = src.id
        dst.frame = src.frame
        dst.rotation = src.rotation
        dst.opacity = src.opacity
        dst.zIndex = src.zIndex
        dst.frameStyle = src.frameStyle
        dst.frameColor = src.frameColor
        dst.tiltAngle = src.tiltAngle
        dst.elevationAngle = src.elevationAngle
        dst.showReflection = src.showReflection
        dst.showShadow = src.showShadow
    }
}
