import AppKit
import CoreGraphics

// MARK: - Frame2DRenderer
// Draws a flat 2D device frame using NSBezierPath + CGContext.

class Frame2DRenderer {

    // Main entry point: draw device frame (and optional screen image) into `rect` of `ctx`.
    func render(
        model: DeviceModel,
        color: FrameColor,
        screenImage: NSImage?,
        showReflection: Bool,
        showShadow: Bool,
        in rect: CGRect,
        context ctx: CGContext
    ) {
        let geo = model.geometry
        let colors = model.bodyColor(for: color)

        ctx.saveGState()

        // Drop shadow behind the body
        if showShadow {
            ctx.setShadow(offset: CGSize(width: 0, height: -rect.height * 0.02),
                          blur: rect.height * 0.04,
                          color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.45))
        }

        // Body path
        let bodyPath = roundedRectPath(rect: rect, radius: rect.width * geo.cornerRadius)
        ctx.setFillColor(colors.body)
        ctx.addPath(bodyPath)
        ctx.fillPath()

        ctx.setShadow(offset: .zero, blur: 0, color: nil)

        // Screen rect (inset from body)
        let screenRect = CGRect(
            x: rect.minX + rect.width * geo.sideBezel,
            y: rect.minY + rect.height * geo.bottomBezel,
            width: rect.width * (1 - 2 * geo.sideBezel),
            height: rect.height * (1 - geo.bezelInset - geo.bottomBezel)
        )

        // Fill screen area
        ctx.saveGState()
        let screenCorner = rect.width * geo.cornerRadius * 0.4
        let screenPath = roundedRectPath(rect: screenRect, radius: screenCorner)
        ctx.addPath(screenPath)
        ctx.clip()

        if let img = screenImage {
            drawImage(img, in: screenRect, contentMode: .fill, context: ctx)
        } else {
            ctx.setFillColor(colors.screen)
            ctx.fill(screenRect)
        }

        ctx.restoreGState()

        // Notch / Dynamic Island / Punch hole
        drawNotch(geo: geo, bodyRect: rect, context: ctx, bodyColor: colors.body)

        // Side buttons
        drawButtons(geo: geo, bodyRect: rect, context: ctx, bodyColor: colors.body)

        // Home button
        if geo.hasHomeButton {
            drawHomeButton(bodyRect: rect, context: ctx, bodyColor: colors.body)
        }

        // Glossy reflection overlay
        if showReflection {
            drawReflection(in: rect, cornerRadius: rect.width * geo.cornerRadius, context: ctx)
        }

        // Thin border highlight
        ctx.setStrokeColor(colors.highlight)
        ctx.setLineWidth(max(1, rect.width * 0.005))
        ctx.addPath(bodyPath)
        ctx.strokePath()

        ctx.restoreGState()
    }

    // MARK: - Private helpers

    private func drawNotch(
        geo: DeviceGeometry,
        bodyRect: CGRect,
        context ctx: CGContext,
        bodyColor: CGColor
    ) {
        let w = bodyRect.width
        let h = bodyRect.height

        switch geo.notchStyle {
        case .none:
            break

        case .notch(let wFrac, let hFrac):
            let nw = w * wFrac
            let nh = h * hFrac
            let nx = bodyRect.midX - nw / 2
            let ny = bodyRect.maxY - nh
            let path = NSBezierPath(
                roundedRect: CGRect(x: nx, y: ny, width: nw, height: nh),
                xRadius: nh * 0.5,
                yRadius: nh * 0.5
            )
            ctx.setFillColor(bodyColor)
            ctx.addPath(path.cgPath)
            ctx.fillPath()

        case .dynamicIsland(let wFrac, let hFrac):
            let iw = w * wFrac
            let ih = h * hFrac
            let ix = bodyRect.midX - iw / 2
            let iy = bodyRect.maxY - ih - h * geo.bezelInset * 0.5
            let path = NSBezierPath(
                roundedRect: CGRect(x: ix, y: iy, width: iw, height: ih),
                xRadius: ih * 0.5,
                yRadius: ih * 0.5
            )
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            ctx.addPath(path.cgPath)
            ctx.fillPath()

        case .punchHole(let frac):
            let r = w * frac * 0.5
            let cx = bodyRect.midX
            let cy = bodyRect.maxY - h * geo.bezelInset * 0.5 - r
            let path = CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2), transform: nil)
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            ctx.addPath(path)
            ctx.fillPath()
        }
    }

    private func drawButtons(
        geo: DeviceGeometry,
        bodyRect: CGRect,
        context ctx: CGContext,
        bodyColor: CGColor
    ) {
        let w = bodyRect.width
        let h = bodyRect.height

        ctx.setFillColor(bodyColor)

        switch geo.buttonLayout {
        case .iphone:
            // Left side: volume up, volume down, silent switch
            let btnW = w * 0.025
            let silentH = h * 0.05
            let volH = h * 0.07
            // Silent switch
            let silentRect = CGRect(x: bodyRect.minX - btnW * 0.6, y: bodyRect.maxY - h * 0.30, width: btnW, height: silentH)
            ctx.addPath(roundedButtonRect(silentRect, radius: btnW * 0.3)); ctx.fillPath()
            // Vol +
            let volUpRect = CGRect(x: bodyRect.minX - btnW * 0.6, y: bodyRect.maxY - h * 0.44, width: btnW, height: volH)
            ctx.addPath(roundedButtonRect(volUpRect, radius: btnW * 0.3)); ctx.fillPath()
            // Vol -
            let volDnRect = CGRect(x: bodyRect.minX - btnW * 0.6, y: bodyRect.maxY - h * 0.55, width: btnW, height: volH)
            ctx.addPath(roundedButtonRect(volDnRect, radius: btnW * 0.3)); ctx.fillPath()
            // Right: power
            let powerRect = CGRect(x: bodyRect.maxX - btnW * 0.4, y: bodyRect.maxY - h * 0.42, width: btnW, height: h * 0.09)
            ctx.addPath(roundedButtonRect(powerRect, radius: btnW * 0.3)); ctx.fillPath()

        case .ipad:
            // Right: volume up/down
            let btnW = w * 0.03
            let volH = h * 0.06
            let volUpRect = CGRect(x: bodyRect.maxX - btnW * 0.4, y: bodyRect.maxY - h * 0.30, width: btnW, height: volH)
            ctx.addPath(roundedButtonRect(volUpRect, radius: btnW * 0.3)); ctx.fillPath()
            let volDnRect = CGRect(x: bodyRect.maxX - btnW * 0.4, y: bodyRect.maxY - h * 0.40, width: btnW, height: volH)
            ctx.addPath(roundedButtonRect(volDnRect, radius: btnW * 0.3)); ctx.fillPath()
            // Top: power
            let powerH = w * 0.07
            let powerRect = CGRect(x: bodyRect.midX - powerH / 2, y: bodyRect.maxY - btnW * 0.4, width: powerH, height: btnW)
            ctx.addPath(roundedButtonRect(powerRect, radius: btnW * 0.3)); ctx.fillPath()

        case .android:
            // Right side: power + volume
            let btnW = w * 0.025
            let powerRect = CGRect(x: bodyRect.maxX - btnW * 0.4, y: bodyRect.maxY - h * 0.38, width: btnW, height: h * 0.07)
            ctx.addPath(roundedButtonRect(powerRect, radius: btnW * 0.3)); ctx.fillPath()
            let volRect = CGRect(x: bodyRect.maxX - btnW * 0.4, y: bodyRect.maxY - h * 0.52, width: btnW, height: h * 0.10)
            ctx.addPath(roundedButtonRect(volRect, radius: btnW * 0.3)); ctx.fillPath()

        case .mac, .none:
            break
        }
    }

    private func drawHomeButton(bodyRect: CGRect, context ctx: CGContext, bodyColor: CGColor) {
        let r = bodyRect.width * 0.08
        let cx = bodyRect.midX
        let cy = bodyRect.minY + bodyRect.height * 0.075
        let ring = CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2), transform: nil)
        let inner = CGPath(ellipseIn: CGRect(x: cx - r * 0.7, y: cy - r * 0.7, width: r * 1.4, height: r * 1.4), transform: nil)

        ctx.setStrokeColor(CGColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 0.6))
        ctx.setLineWidth(bodyRect.width * 0.008)
        ctx.addPath(ring)
        ctx.strokePath()
        ctx.addPath(inner)
        ctx.strokePath()
    }

    private func drawReflection(in rect: CGRect, cornerRadius: CGFloat, context ctx: CGContext) {
        // Draw a subtle white gradient from top-left
        let reflectionRect = CGRect(x: rect.minX, y: rect.midY, width: rect.width, height: rect.height / 2)
        let path = roundedRectPath(rect: rect, radius: cornerRadius)
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let colors = [
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.12),
            CGColor(red: 1, green: 1, blue: 1, alpha: 0)
        ] as CFArray
        let locations: [CGFloat] = [0, 1]
        if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locations) {
            ctx.drawLinearGradient(gradient,
                                   start: CGPoint(x: rect.minX, y: reflectionRect.maxY),
                                   end: CGPoint(x: rect.minX, y: reflectionRect.minY),
                                   options: [])
        }
        ctx.restoreGState()
    }

    // MARK: - Path helpers

    private func roundedRectPath(rect: CGRect, radius: CGFloat) -> CGPath {
        NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).cgPath
    }

    private func roundedButtonRect(_ rect: CGRect, radius: CGFloat) -> CGPath {
        NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).cgPath
    }

    private func drawImage(_ image: NSImage, in rect: CGRect, contentMode: ImageElement.ImageContentMode, context ctx: CGContext) {
        let imageSize = image.size
        let destRect: CGRect

        switch contentMode {
        case .stretch:
            destRect = rect
        case .fit:
            let scale = min(rect.width / imageSize.width, rect.height / imageSize.height)
            let w = imageSize.width * scale
            let h = imageSize.height * scale
            destRect = CGRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h)
        case .fill:
            let scale = max(rect.width / imageSize.width, rect.height / imageSize.height)
            let w = imageSize.width * scale
            let h = imageSize.height * scale
            destRect = CGRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h)
        }

        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        ctx.draw(cgImage, in: destRect)
    }
}

// MARK: - NSBezierPath CGPath bridge

extension NSBezierPath {
    var cgPath: CGPath {
        let path = CGMutablePath()
        var points = [CGPoint](repeating: .zero, count: 3)
        for i in 0 ..< elementCount {
            let type = element(at: i, associatedPoints: &points)
            switch type {
            case .moveTo:   path.move(to: points[0])
            case .lineTo:   path.addLine(to: points[0])
            case .curveTo:  path.addCurve(to: points[2], control1: points[0], control2: points[1])
            case .closePath: path.closeSubpath()
            case .cubicCurveTo: path.addCurve(to: points[2], control1: points[0], control2: points[1])
            case .quadraticCurveTo: path.addQuadCurve(to: points[1], control: points[0])
            @unknown default: break
            }
        }
        return path
    }
}
