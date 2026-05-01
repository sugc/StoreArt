import AppKit

// MARK: - TemplateController

class TemplateController {

    private let renderer = CanvasRenderer()

    // MARK: - Import / Export

    func importTemplate(from url: URL) throws -> Template {
        try Template.load(from: url)
    }

    func exportTemplate(_ template: Template, to url: URL) throws {
        try template.save(to: url)
    }

    // MARK: - Apply template (substitute screen images per size)

    func apply(_ template: Template, screenImages: [StoreSizeConfig: NSImage]) -> [Canvas] {
        var canvases: [Canvas] = []
        for var canvas in template.canvases {
            for (idx, wrapper) in canvas.elementWrappers.enumerated() {
                if let frame = wrapper.element as? DeviceFrameElement,
                   let img = screenImages[canvas.storeSize],
                   let path = saveTempImage(img, name: "\(canvas.storeSize.filenameStem)_screen.png") {
                    canvas.elementWrappers[idx] = CanvasElementWrapper(
                        DeviceFrameElement(copying: frame, screenImagePath: path)
                    )
                }
            }
            canvases.append(canvas)
        }
        return canvases
    }

    // MARK: - Batch generate & export

    func generateAll(
        template: Template,
        screenImages: [StoreSizeConfig: NSImage],
        outputDir: URL
    ) throws -> [URL] {
        let canvases = apply(template, screenImages: screenImages)
        var results: [URL] = []
        for canvas in canvases {
            let filename = "\(canvas.storeSize.filenameStem).png"
            let url = outputDir.appendingPathComponent(filename)
            try renderer.exportPNG(canvas: canvas, size: canvas.storeSize, to: url, templateDir: outputDir)
            results.append(url)
        }
        return results
    }

    // MARK: - Helpers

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
}
