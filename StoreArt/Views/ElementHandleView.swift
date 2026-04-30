import AppKit

// MARK: - HandlePosition

enum HandlePosition: CaseIterable {
    case topLeft, topCenter, topRight
    case middleLeft, middleRight
    case bottomLeft, bottomCenter, bottomRight

    func point(in rect: CGRect) -> CGPoint {
        switch self {
        case .topLeft:     return CGPoint(x: rect.minX, y: rect.minY)
        case .topCenter:   return CGPoint(x: rect.midX, y: rect.minY)
        case .topRight:    return CGPoint(x: rect.maxX, y: rect.minY)
        case .middleLeft:  return CGPoint(x: rect.minX, y: rect.midY)
        case .middleRight: return CGPoint(x: rect.maxX, y: rect.midY)
        case .bottomLeft:  return CGPoint(x: rect.minX, y: rect.maxY)
        case .bottomCenter:return CGPoint(x: rect.midX, y: rect.maxY)
        case .bottomRight: return CGPoint(x: rect.maxX, y: rect.maxY)
        }
    }

    // Which edges this handle affects
    var affectsLeft: Bool   { self == .topLeft  || self == .middleLeft  || self == .bottomLeft }
    var affectsRight: Bool  { self == .topRight || self == .middleRight || self == .bottomRight }
    var affectsTop: Bool    { self == .topLeft  || self == .topCenter   || self == .topRight }
    var affectsBottom: Bool { self == .bottomLeft || self == .bottomCenter || self == .bottomRight }
}

// MARK: - ElementHandleView

class ElementHandleView: NSView {

    let position: HandlePosition

    init(position: HandlePosition) {
        self.position = position
        super.init(frame: .zero)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: bounds.insetBy(dx: 1, dy: 1))
        ctx.setStrokeColor(NSColor.systemBlue.cgColor)
        ctx.setLineWidth(1.5)
        ctx.strokeEllipse(in: bounds.insetBy(dx: 1, dy: 1))
    }

    // Selection outline (drawn by CanvasView over the selected element)
    static func drawSelectionBorder(in rect: CGRect, context ctx: CGContext) {
        ctx.setStrokeColor(NSColor.systemBlue.withAlphaComponent(0.8).cgColor)
        ctx.setLineWidth(1.5)
        ctx.setLineDash(phase: 0, lengths: [4, 3])
        ctx.stroke(rect)
        ctx.setLineDash(phase: 0, lengths: [])
    }
}
