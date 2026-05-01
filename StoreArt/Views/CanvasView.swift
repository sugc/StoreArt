import AppKit

// MARK: - CanvasView
// Layer-backed NSView that renders the canvas and handles element selection/drag/resize.

class CanvasView: NSView {

    var canvasController: CanvasController
    var displayScale: CGFloat = 1.0      // canvas pixel / display point ratio
    private var renderer = CanvasRenderer()

    private var handleViews: [ElementHandleView] = []

    private enum DragMode { case none, move(UUID, CGPoint), resize(UUID, HandlePosition) }
    private var dragMode: DragMode = .none

    init(canvasController: CanvasController) {
        self.canvasController = canvasController
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.white.cgColor
        canvasController.addSelectionObserver(self) { [weak self] id in
            self?.updateSelection(id)
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        ctx.translateBy(x: 0, y: bounds.height)
        ctx.scaleBy(x: 1, y: -1)

        let canvas = canvasController.canvas
        let templateDir = canvasController.templateDirectory

        let preview = renderer.renderPreview(canvas: canvas, displaySize: bounds.size, templateDir: templateDir)
        if let cg = preview.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            ctx.draw(cg, in: bounds)
        }
    }

    // MARK: - Hit testing

    private func element(at point: CGPoint) -> CanvasElement? {
        let canvas = canvasController.canvas
        let size = bounds.size
        for element in canvas.sortedElements.reversed() {
            let rect = element.frame.toCGRect(canvasSize: size)
            if rect.contains(point) { return element }
        }
        return nil
    }

    // MARK: - Mouse events

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)

        for handle in handleViews {
            let handlePt = convert(pt, to: handle)
            if handle.bounds.contains(handlePt) {
                if let id = canvasController.selectedElementID {
                    dragMode = .resize(id, handle.position)
                }
                return
            }
        }

        if let el = element(at: pt) {
            canvasController.select(id: el.id)
            dragMode = .move(el.id, pt)
        } else {
            canvasController.select(id: nil)
            dragMode = .none
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let delta = CGSize(width: event.deltaX, height: event.deltaY)

        switch dragMode {
        case .none: break

        case .move(let id, _):
            let canvasSize = bounds.size
            let dx = delta.width / canvasSize.width
            let dy = -delta.height / canvasSize.height
            canvasController.moveElement(id: id, deltaX: dx, deltaY: dy)
            needsDisplay = true

        case .resize(let id, let position):
            let canvasSize = bounds.size
            let dx = delta.width / canvasSize.width
            let dy = -delta.height / canvasSize.height
            canvasController.resizeElement(id: id, handlePosition: position, deltaX: dx, deltaY: dy)
            needsDisplay = true
        }
    }

    override func mouseUp(with event: NSEvent) {
        dragMode = .none
    }

    // MARK: - Selection handles

    func updateSelection(_ id: UUID?) {
        handleViews.forEach { $0.removeFromSuperview() }
        handleViews.removeAll()

        guard let id = id,
              let el = canvasController.canvas.elements.first(where: { $0.id == id }) else {
            needsDisplay = true
            return
        }

        let rect = el.frame.toCGRect(canvasSize: bounds.size)
        let handleSize: CGFloat = 10

        for pos in HandlePosition.allCases {
            let hpt = pos.point(in: rect)
            let hv = ElementHandleView(position: pos)
            hv.frame = CGRect(x: hpt.x - handleSize / 2, y: hpt.y - handleSize / 2,
                              width: handleSize, height: handleSize)
            addSubview(hv)
            handleViews.append(hv)
        }

        needsDisplay = true
    }

    // MARK: - Key events (delete selected element)

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 51 || event.keyCode == 117 {  // delete / forward delete
            canvasController.deleteSelected()
        } else {
            super.keyDown(with: event)
        }
    }
}
