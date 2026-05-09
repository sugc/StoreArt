import AppKit
import SceneKit

// MARK: - CanvasView
// Layer-backed NSView that renders the canvas and handles element selection/drag/resize.
//
// Render strategy — two independent tracks:
//   Fast track (.none AA): fires immediately on every interaction event, chains on stale token,
//                          uses the fast SCNRenderer so it never waits on a quality render.
//   Quality track (MSAA+supersample): debounced 120 ms after the last fast render settles.
//                                     Result is discarded if a new event fires during the render.

class CanvasView: NSView {

    var canvasController: CanvasController
    var displayScale: CGFloat = 1.0
    private var renderer = CanvasRenderer()

    private var handleViews: [ElementHandleView] = []

    private enum DragMode { case none, move(UUID, CGPoint), resize(UUID, HandlePosition) }
    private var dragMode: DragMode = .none

    // Render state
    private var currentImage: NSImage?
    private var renderToken = 0       // incremented on every state change
    private var fastInFlight = false
    private var qualityWorkItem: DispatchWorkItem?

    init(canvasController: CanvasController) {
        self.canvasController = canvasController
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.white.cgColor
        canvasController.addSelectionObserver(self) { [weak self] id in
            self?.updateSelection(id)
        }
        canvasController.addCanvasObserver(self) { [weak self] in
            self?.scheduleRender(antialiasingMode: .none)
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    deinit {
        canvasController.removeObservers(for: self)
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.translateBy(x: 0, y: bounds.height)
        ctx.scaleBy(x: 1, y: -1)
        if let cg = currentImage?.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            ctx.draw(cg, in: bounds)
        }
    }

    override func layout() {
        super.layout()
        scheduleRender(antialiasingMode: .none)
    }

    // MARK: - Two-track async render

    func scheduleRender(antialiasingMode: SCNAntialiasingMode = .multisampling4X) {
        guard bounds.size.width > 0, bounds.size.height > 0 else { return }
        renderToken &+= 1
        if antialiasingMode == .none {
            // Interaction event: cancel any pending quality render, start/continue fast track
            qualityWorkItem?.cancel()
            qualityWorkItem = nil
            guard !fastInFlight else { return }
            executeFastRender()
        } else {
            // Non-interaction update (e.g. undo, import): fast render first for immediate feedback
            guard !fastInFlight else { return }
            executeFastRender()
        }
    }

    private func executeFastRender() {
        fastInFlight = true
        let token = renderToken
        let canvas = canvasController.canvas
        let displaySize = bounds.size
        let templateDir = canvasController.templateDirectory

        DispatchQueue.global(qos: .userInteractive).async { [weak self] in
            guard let self else { return }
            let image = self.renderer.renderPreview(canvas: canvas, displaySize: displaySize,
                                                    templateDir: templateDir,
                                                    antialiasingMode: .none)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.fastInFlight = false
                self.currentImage = image
                self.needsDisplay = true

                if self.renderToken != token {
                    // More events arrived during this render; do another fast pass
                    self.executeFastRender()
                } else {
                    // Settled: schedule one quality pass after a short debounce
                    let item = DispatchWorkItem { [weak self] in self?.executeQualityRender() }
                    self.qualityWorkItem = item
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: item)
                }
            }
        }
    }

    private func executeQualityRender() {
        qualityWorkItem = nil
        let token = renderToken
        let canvas = canvasController.canvas
        let displaySize = bounds.size
        let templateDir = canvasController.templateDirectory

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let image = self.renderer.renderPreview(canvas: canvas, displaySize: displaySize,
                                                    templateDir: templateDir,
                                                    antialiasingMode: .multisampling4X)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                // Discard if any new event fired while quality render was running
                guard self.renderToken == token else { return }
                self.currentImage = image
                self.needsDisplay = true
            }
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
            canvasController.moveElementDirect(id: id, deltaX: dx, deltaY: dy)
            repositionHandles()
            scheduleRender(antialiasingMode: .none)

        case .resize(let id, let position):
            let canvasSize = bounds.size
            let dx = delta.width / canvasSize.width
            let dy = -delta.height / canvasSize.height
            canvasController.resizeElementDirect(id: id, handlePosition: position, deltaX: dx, deltaY: dy)
            repositionHandles()
            scheduleRender(antialiasingMode: .none)
        }
    }

    override func mouseUp(with event: NSEvent) {
        if case .none = dragMode {} else {
            canvasController.broadcastChange()
        }
        dragMode = .none
    }

    // MARK: - Selection handles

    func updateSelection(_ id: UUID?) {
        handleViews.forEach { $0.removeFromSuperview() }
        handleViews.removeAll()
        guard let id = id,
              let el = canvasController.canvas.elements.first(where: { $0.id == id }) else { return }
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
    }

    private func repositionHandles() {
        guard let id = canvasController.selectedElementID,
              let el = canvasController.canvas.elements.first(where: { $0.id == id }) else { return }
        let rect = el.frame.toCGRect(canvasSize: bounds.size)
        let handleSize: CGFloat = 10
        for (hv, pos) in zip(handleViews, HandlePosition.allCases) {
            let hpt = pos.point(in: rect)
            hv.frame = CGRect(x: hpt.x - handleSize / 2, y: hpt.y - handleSize / 2,
                              width: handleSize, height: handleSize)
        }
    }

    // MARK: - Key events

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 51 || event.keyCode == 117 {
            canvasController.deleteSelected()
        } else {
            super.keyDown(with: event)
        }
    }
}
