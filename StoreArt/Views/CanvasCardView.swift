import AppKit
import QuartzCore
import SceneKit

class CanvasCardView: NSView {

    var onClose: (() -> Void)?
    var onSelect: (() -> Void)?

    private let canvasController: CanvasController
    private let index: Int
    private let renderer = CanvasRenderer()

    private let contentView = NSView()
    private let imageView = NSImageView()
    private let closeButton = NSView()

    // Advances on every state change so a completing render can detect staleness.
    private var renderToken = 0
    // Throttle: only one background render in flight at a time.
    private var isRendering = false
    private var lastBoundsSize: CGSize = .zero

    init(canvasController: CanvasController, index: Int) {
        self.canvasController = canvasController
        self.index = index
        super.init(frame: .zero)
        setupViews()
        setupObserver()
        scheduleRender()
    }

    required init?(coder: NSCoder) { fatalError() }

    deinit {
        canvasController.removeObservers(for: self)
    }

    private func setupViews() {
        wantsLayer = false

        contentView.wantsLayer = true
        contentView.layer?.cornerRadius = 12
        contentView.layer?.masksToBounds = true
        contentView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(contentView)

        NSLayoutConstraint.activate([
            contentView.leadingAnchor.constraint(equalTo: leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: trailingAnchor),
            contentView.topAnchor.constraint(equalTo: topAnchor),
            contentView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        imageView.imageScaling = .scaleAxesIndependently
        imageView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imageView)

        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])

        closeButton.wantsLayer = true
        closeButton.layer?.backgroundColor = NSColor.systemRed.cgColor
        closeButton.layer?.cornerRadius = 6
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(closeButton)

        NSLayoutConstraint.activate([
            closeButton.widthAnchor.constraint(equalToConstant: 12),
            closeButton.heightAnchor.constraint(equalToConstant: 12),
            closeButton.centerXAnchor.constraint(equalTo: leadingAnchor),
            closeButton.centerYAnchor.constraint(equalTo: topAnchor)
        ])

        let closeGesture = NSClickGestureRecognizer(target: self, action: #selector(closeClicked))
        closeButton.addGestureRecognizer(closeGesture)

        let selectGesture = NSClickGestureRecognizer(target: self, action: #selector(selectClicked))
        contentView.addGestureRecognizer(selectGesture)

        refreshSelection()
    }

    private func setupObserver() {
        canvasController.addCanvasObserver(self) { [weak self] in
            self?.scheduleRender()
        }
    }

    func refreshSelection() {
        let isSelected = index == canvasController.activeIndex
        if isSelected {
            contentView.layer?.borderColor = NSColor.controlAccentColor.cgColor
            contentView.layer?.borderWidth = 2
        } else {
            contentView.layer?.borderColor = nil
            contentView.layer?.borderWidth = 0
        }
    }

    override func layout() {
        super.layout()
        if bounds.size != lastBoundsSize, bounds.size != .zero {
            lastBoundsSize = bounds.size
            scheduleRender()
        }
    }

    func triggerRerender() { scheduleRender() }

    // MARK: - Throttled rendering

    private func scheduleRender(antialiasingMode: SCNAntialiasingMode = .multisampling4X) {
        guard bounds.size.width > 0, bounds.size.height > 0 else { return }
        renderToken &+= 1
        // If a render is already running, let it finish; it will detect the stale token
        // and fire one more pass automatically.
        guard !isRendering else { return }
        executeRender(antialiasingMode: antialiasingMode)
    }

    private func executeRender(antialiasingMode: SCNAntialiasingMode) {
        isRendering = true
        let token = renderToken
        let canvas = canvasController.canvases.indices.contains(index)
            ? canvasController.canvases[index]
            : canvasController.canvas
        let displaySize = bounds.size
        let templateDir = canvasController.templateDirectory

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let image = self.renderer.renderPreview(canvas: canvas, displaySize: displaySize,
                                                    templateDir: templateDir,
                                                    antialiasingMode: antialiasingMode)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.isRendering = false
                if self.renderToken != token {
                    // State changed during the render; do one final high-quality pass.
                    self.executeRender(antialiasingMode: .multisampling4X)
                } else {
                    self.imageView.image = image
                }
            }
        }
    }

    @objc private func closeClicked() { onClose?() }
    @objc private func selectClicked() { onSelect?() }

    // MARK: - 3D rotate (drag) + pan (scroll)

    private var dragAnchor: CGPoint = .zero
    private var dragUndoRecorded = false
    private var scrollUndoRecorded = false
    private var magnifyUndoRecorded = false
    private var scrollUndoResetTimer: DispatchWorkItem?

    override func mouseDown(with event: NSEvent) {
        dragAnchor = convert(event.locationInWindow, from: nil)
        dragUndoRecorded = false
        super.mouseDown(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        let loc = convert(event.locationInWindow, from: nil)
        let dx = Double(loc.x - dragAnchor.x)
        let dy = Double(loc.y - dragAnchor.y)
        dragAnchor = loc

        if !dragUndoRecorded {
            dragUndoRecorded = true
            canvasController.beginDeviceInteraction(canvasIndex: index)
        }
        // Bypass notifyCanvasChanged() to avoid triggering the full observer cascade on every frame.
        canvasController.rotateDirect(canvasIndex: index, deltaTilt: dx * 0.4, deltaElev: -dy * 0.4)
        // Schedule a fast no-AA render; the throttle ensures only one is in flight.
        scheduleRender(antialiasingMode: .none)
    }

    override func mouseUp(with event: NSEvent) {
        if dragUndoRecorded {
            // Notify all observers (inspector, etc.) once at the end of the gesture.
            canvasController.broadcastChange()
        }
        dragUndoRecorded = false
        super.mouseUp(with: event)
    }

    override func scrollWheel(with event: NSEvent) {
        let sx = event.scrollingDeltaX
        let sy = event.scrollingDeltaY
        guard abs(sx) > 0.1 || abs(sy) > 0.1 else {
            super.scrollWheel(with: event)
            return
        }

        if event.phase == .began { scrollUndoRecorded = false }
        if !scrollUndoRecorded {
            scrollUndoRecorded = true
            canvasController.beginDeviceInteraction(canvasIndex: index)
            if event.phase.isEmpty { scheduleScrollUndoReset() }
        }
        if event.phase == .ended || event.phase == .cancelled {
            scrollUndoRecorded = false
            canvasController.broadcastChange()
        }

        canvasController.panDirect(
            canvasIndex: index,
            normDX:  Double(sx) / Double(max(bounds.width,  1)),
            normDY:  Double(sy) / Double(max(bounds.height, 1))
        )
        scheduleRender(antialiasingMode: .none)
        // Consume the event — prevents outer NSScrollView from scrolling.
    }

    private func scheduleScrollUndoReset() {
        scrollUndoResetTimer?.cancel()
        let item = DispatchWorkItem { [weak self] in self?.scrollUndoRecorded = false }
        scrollUndoResetTimer = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: item)
    }

    // MARK: - Pinch to scale

    override func magnify(with event: NSEvent) {
        if event.phase == .began { magnifyUndoRecorded = false }
        if !magnifyUndoRecorded {
            magnifyUndoRecorded = true
            canvasController.beginDeviceInteraction(canvasIndex: index)
        }
        if event.phase == .ended || event.phase == .cancelled {
            magnifyUndoRecorded = false
            canvasController.broadcastChange()
        }
        canvasController.scaleDirect(canvasIndex: index, factor: 1.0 + event.magnification)
        scheduleRender(antialiasingMode: .none)
    }
}
