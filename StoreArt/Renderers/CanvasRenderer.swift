import AppKit
import CoreGraphics
import SceneKit

// MARK: - CanvasRenderer
// Composites all canvas elements into a full-resolution NSImage for export.

class CanvasRenderer {

    private let frame3D = Frame3DRenderer()

    // MARK: - Main render

    func render(canvas: Canvas, pixelSize: CGSize, templateDir: URL?,
                antialiasingMode: SCNAntialiasingMode = .multisampling4X) -> NSImage {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let ctx = CGContext(
            data: nil,
            width: Int(pixelSize.width),
            height: Int(pixelSize.height),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo.rawValue
        ) else {
            return NSImage(size: pixelSize)
        }

        // Flip coordinate system so (0,0) is top-left
        ctx.translateBy(x: 0, y: pixelSize.height)
        ctx.scaleBy(x: 1, y: -1)

        let canvasBounds = CGRect(origin: .zero, size: pixelSize)

        // Background
        drawBackground(canvas.background, in: canvasBounds, templateDir: templateDir, context: ctx)

        // Elements sorted by zIndex
        for element in canvas.sortedElements {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(element.opacity))
            let rect = element.frame.toCGRect(canvasSize: pixelSize)

            if element.rotation != 0 {
                applyRotation(angle: element.rotation, rect: rect, context: ctx)
            }

            drawElement(element, in: rect, canvasSize: pixelSize, templateDir: templateDir,
                        antialiasingMode: antialiasingMode, context: ctx)
            ctx.restoreGState()
        }

        guard let cgImage = ctx.makeImage() else { return NSImage(size: pixelSize) }
        let image = NSImage(size: pixelSize)
        image.addRepresentation(NSBitmapImageRep(cgImage: cgImage))
        return image
    }

    // MARK: - Export

    func exportPNG(canvas: Canvas, size: StoreSizeConfig, to url: URL, templateDir: URL?) throws {
        let img = render(canvas: canvas, pixelSize: size.pixelSize, templateDir: templateDir)
        guard let tiff = img.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let data = rep.representation(using: .png, properties: [:]) else {
            throw RenderError.encodingFailed
        }
        try data.write(to: url, options: .atomic)
    }

    func batchExport(canvases: [Canvas], outputDir: URL, templateDir: URL?) throws -> [URL] {
        var results: [URL] = []
        for canvas in canvases {
            let name = "\(canvas.storeSize.filenameStem).png"
            let url = outputDir.appendingPathComponent(name)
            try exportPNG(canvas: canvas, size: canvas.storeSize, to: url, templateDir: templateDir)
            results.append(url)
        }
        return results
    }

    // MARK: - Background

    private func drawBackground(_ config: BackgroundConfig, in rect: CGRect, templateDir: URL?, context ctx: CGContext) {
        switch config.type {
        case .solidColor:
            if let color = NSColor(hexString: config.colorHex)?.cgColor {
                ctx.setFillColor(color)
                ctx.fill(rect)
            }

        case .gradient:
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let stops = config.gradientStops
            let colors = stops.compactMap { NSColor(hexString: $0.colorHex)?.cgColor } as CFArray
            let locs = stops.map { CGFloat($0.location) }
            guard let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locs) else { return }
            let angle = config.gradientAngle * .pi / 180
            let startX = rect.midX - cos(angle) * rect.width / 2
            let startY = rect.midY - sin(angle) * rect.height / 2
            let endX   = rect.midX + cos(angle) * rect.width / 2
            let endY   = rect.midY + sin(angle) * rect.height / 2
            ctx.drawLinearGradient(gradient,
                                   start: CGPoint(x: startX, y: startY),
                                   end: CGPoint(x: endX, y: endY),
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])

        case .image:
            let img: NSImage?
            if config.imagePath.hasPrefix("/") {
                img = NSImage(contentsOfFile: config.imagePath)
            } else if let dir = templateDir {
                img = NSImage(contentsOf: dir.appendingPathComponent(config.imagePath))
            } else {
                img = nil
            }
            if let img = img, let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                drawCGImage(cg, in: rect, contentMode: config.imageContentMode, context: ctx)
            }
        }
    }

    // MARK: - Element dispatch

    private func drawElement(
        _ element: CanvasElement,
        in rect: CGRect,
        canvasSize: CGSize,
        templateDir: URL?,
        antialiasingMode: SCNAntialiasingMode,
        context ctx: CGContext
    ) {
        switch element.type {
        case .text:
            guard let el = element as? TextElement else { return }
            drawText(el, in: rect, canvasSize: canvasSize, context: ctx)
        case .image:
            guard let el = element as? ImageElement else { return }
            if let img = el.resolvedImage(templateDir: templateDir),
               let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                ctx.saveGState()
                if el.cornerRadius > 0 {
                    let r = min(rect.width, rect.height) * el.cornerRadius
                    let path = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
                    ctx.addPath(path)
                    ctx.clip()
                }
                drawCGImage(cg, in: rect, contentMode: el.contentMode, context: ctx)
                ctx.restoreGState()
            }
        case .deviceFrame:
            guard let el = element as? DeviceFrameElement else { return }
            drawDeviceFrame(el, in: rect, templateDir: templateDir,
                            antialiasingMode: antialiasingMode, context: ctx)
        }
    }

    // MARK: - Text rendering

    private func drawText(_ el: TextElement, in rect: CGRect, canvasSize: CGSize, context ctx: CGContext) {
        let font = el.resolvedFont(canvasHeight: canvasSize.height)
        let color = el.resolvedColor()

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = el.nsTextAlignment
        paragraphStyle.lineSpacing = el.lineSpacing * canvasSize.height

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraphStyle
        ]

        // NSAttributedString drawing needs NSGraphicsContext
        NSGraphicsContext.saveGraphicsState()
        let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
        NSGraphicsContext.current = nsCtx
        let str = NSAttributedString(string: el.text, attributes: attrs)
        str.draw(in: rect)
        NSGraphicsContext.restoreGraphicsState()
    }

    // MARK: - Device frame rendering

    private func drawDeviceFrame(_ el: DeviceFrameElement, in rect: CGRect, templateDir: URL?,
                                 antialiasingMode: SCNAntialiasingMode, context ctx: CGContext) {
        let screenImg: NSImage?
        if let path = el.screenImagePath {
            if path.hasPrefix("/") {
                screenImg = NSImage(contentsOfFile: path)
            } else if let dir = templateDir {
                screenImg = NSImage(contentsOf: dir.appendingPathComponent(path))
            } else {
                screenImg = nil
            }
        } else {
            screenImg = nil
        }

        let img3D = frame3D.render(
            modelName: el.modelName,
            screenImage: screenImg,
            tiltAngle: el.tiltAngle,
            elevationAngle: el.elevationAngle,
            rollAngle: el.rollAngle,
            size: rect.size,
            antialiasingMode: antialiasingMode
        )
        if let cg = img3D.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            ctx.draw(cg, in: rect)
        }
    }

    // MARK: - Image helpers

    private func drawCGImage(_ image: CGImage, in rect: CGRect, contentMode: ImageElement.ImageContentMode, context ctx: CGContext) {
        let imageW = CGFloat(image.width)
        let imageH = CGFloat(image.height)
        let destRect: CGRect

        switch contentMode {
        case .stretch:
            destRect = rect
        case .fit:
            let scale = min(rect.width / imageW, rect.height / imageH)
            let w = imageW * scale, h = imageH * scale
            destRect = CGRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h)
        case .fill:
            let scale = max(rect.width / imageW, rect.height / imageH)
            let w = imageW * scale, h = imageH * scale
            destRect = CGRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h)
        }

        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.draw(image, in: destRect)
        ctx.restoreGState()
    }

    private func applyRotation(angle: Double, rect: CGRect, context ctx: CGContext) {
        let cx = rect.midX, cy = rect.midY
        ctx.translateBy(x: cx, y: cy)
        ctx.rotate(by: CGFloat(-angle * .pi / 180))
        ctx.translateBy(x: -cx, y: -cy)
    }
}

// MARK: - Errors

enum RenderError: Error {
    case encodingFailed
    case contextCreationFailed
}

// MARK: - Preview rendering (for CanvasView, lower resolution)

extension CanvasRenderer {
    func renderPreview(canvas: Canvas, displaySize: CGSize, templateDir: URL?,
                       antialiasingMode: SCNAntialiasingMode = .multisampling4X) -> NSImage {
        render(canvas: canvas, pixelSize: displaySize, templateDir: templateDir,
               antialiasingMode: antialiasingMode)
    }
}
