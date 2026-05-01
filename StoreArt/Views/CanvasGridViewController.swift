import AppKit
import QuartzCore

private let stackSpacing: CGFloat = 20
private let stackEdgeInset: CGFloat = 30
private let defaultAddCardWidth: CGFloat = 230

class CanvasGridViewController: NSViewController {

    private let canvasController: CanvasController

    private let scrollView = NSScrollView()
    private let documentView = NSView()
    private let stackView = NSStackView()

    // Per-card constraints updated on window resize
    private var cardHeightConstraints: [NSLayoutConstraint] = []
    private var cardWidthConstraints:  [NSLayoutConstraint] = []
    private var addCardHeightConstraint: NSLayoutConstraint?
    private var addCardWidthConstraint:  NSLayoutConstraint?
    private var lastScrollHeight: CGFloat = 0

    init(canvasController: CanvasController) {
        self.canvasController = canvasController
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    deinit {
        canvasController.removeObservers(for: self)
    }

    override func loadView() {
        view = NSView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupScrollView()
        setupObservers()
        rebuild()
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        let h = scrollView.bounds.height
        guard h > 0, h != lastScrollHeight else { return }
        lastScrollHeight = h
        updateCardSizes()
    }

    private func effectiveCardHeight() -> CGFloat {
        let h = scrollView.bounds.height
        return h > stackEdgeInset * 2 ? h - stackEdgeInset * 2 : 200
    }

    private func setupScrollView() {
        scrollView.hasHorizontalScroller = true
        scrollView.hasVerticalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        stackView.orientation = .horizontal
        stackView.spacing = stackSpacing
        stackView.alignment = .centerY
        stackView.edgeInsets = NSEdgeInsets(
            top: stackEdgeInset,
            left: stackEdgeInset,
            bottom: stackEdgeInset,
            right: stackEdgeInset
        )
        stackView.translatesAutoresizingMaskIntoConstraints = false
        documentView.addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: documentView.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: documentView.trailingAnchor),
            stackView.topAnchor.constraint(equalTo: documentView.topAnchor),
            stackView.bottomAnchor.constraint(equalTo: documentView.bottomAnchor)
        ])

        scrollView.documentView = documentView
    }

    private func setupObservers() {
        canvasController.addCanvasListObserver(self) { [weak self] in
            DispatchQueue.main.async { self?.rebuild() }
        }
        canvasController.addCanvasObserver(self) { [weak self] in
            DispatchQueue.main.async {
                guard let self else { return }
                self.refreshSelections()
                let idx = self.canvasController.activeIndex
                if idx < self.stackView.arrangedSubviews.count,
                   let card = self.stackView.arrangedSubviews[idx] as? CanvasCardView {
                    card.triggerRerender()
                }
            }
        }
    }

    func rebuild() {
        stackView.arrangedSubviews.forEach { stackView.removeArrangedSubview($0); $0.removeFromSuperview() }
        cardHeightConstraints.removeAll()
        cardWidthConstraints.removeAll()
        addCardHeightConstraint = nil
        addCardWidthConstraint  = nil

        let canvases = canvasController.canvases
        let cardH = effectiveCardHeight()
        var lastCardWidth: CGFloat = defaultAddCardWidth

        for (index, canvas) in canvases.enumerated() {
            let cardWidth = cardH * canvas.storeSize.aspectRatio
            lastCardWidth = cardWidth

            let card = CanvasCardView(canvasController: canvasController, index: index)
            card.translatesAutoresizingMaskIntoConstraints = false
            let hc = card.heightAnchor.constraint(equalToConstant: cardH)
            let wc = card.widthAnchor.constraint(equalToConstant: cardWidth)
            NSLayoutConstraint.activate([hc, wc])
            cardHeightConstraints.append(hc)
            cardWidthConstraints.append(wc)

            card.onClose = { [weak self] in
                self?.canvasController.removeCanvas(at: index)
            }
            card.onSelect = { [weak self] in
                self?.canvasController.selectCanvas(at: index)
            }
            stackView.addArrangedSubview(card)
        }

        let addCard = AddCanvasCardView(width: lastCardWidth)
        addCard.translatesAutoresizingMaskIntoConstraints = false
        let addHc = addCard.heightAnchor.constraint(equalToConstant: cardH)
        let addWc = addCard.widthAnchor.constraint(equalToConstant: lastCardWidth)
        NSLayoutConstraint.activate([addHc, addWc])
        addCardHeightConstraint = addHc
        addCardWidthConstraint  = addWc

        addCard.onAdd = { [weak self] in
            self?.canvasController.addCanvas()
        }
        stackView.addArrangedSubview(addCard)

        updateDocumentViewWidth()
    }

    func refreshSelections() {
        for view in stackView.arrangedSubviews {
            (view as? CanvasCardView)?.refreshSelection()
        }
    }

    private func updateCardSizes() {
        let cardH = effectiveCardHeight()
        let canvases = canvasController.canvases

        for hc in cardHeightConstraints { hc.constant = cardH }
        for (i, wc) in cardWidthConstraints.enumerated() where i < canvases.count {
            wc.constant = cardH * canvases[i].storeSize.aspectRatio
        }
        if let last = canvases.last {
            addCardHeightConstraint?.constant = cardH
            addCardWidthConstraint?.constant  = cardH * last.storeSize.aspectRatio
        }
        updateDocumentViewWidth()
    }

    private func updateDocumentViewWidth() {
        let cardH = effectiveCardHeight()
        let canvases = canvasController.canvases
        var totalWidth: CGFloat = stackEdgeInset * 2

        for canvas in canvases {
            totalWidth += cardH * canvas.storeSize.aspectRatio
        }

        let addCardWidth: CGFloat = canvases.last.map { cardH * $0.storeSize.aspectRatio } ?? defaultAddCardWidth
        totalWidth += addCardWidth + CGFloat(canvases.count) * stackSpacing

        let totalHeight = scrollView.bounds.height > 0 ? scrollView.bounds.height : cardH + stackEdgeInset * 2
        documentView.frame = CGRect(x: 0, y: 0, width: totalWidth, height: totalHeight)
    }
}

private class AddCanvasCardView: NSView {

    var onAdd: (() -> Void)?

    private let dashLayer = CAShapeLayer()
    private let plusLabel = NSTextField(labelWithString: "+")

    init(width: CGFloat) {
        super.init(frame: .zero)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        wantsLayer = true

        dashLayer.fillColor = nil
        dashLayer.strokeColor = NSColor.systemBlue.withAlphaComponent(0.6).cgColor
        dashLayer.lineWidth = 1.5
        dashLayer.lineDashPattern = [6, 4]
        dashLayer.cornerRadius = 12
        layer?.addSublayer(dashLayer)

        plusLabel.stringValue = "+"
        plusLabel.font = NSFont.systemFont(ofSize: 36)
        plusLabel.textColor = .tertiaryLabelColor
        plusLabel.alignment = .center
        plusLabel.isBezeled = false
        plusLabel.drawsBackground = false
        plusLabel.isEditable = false
        plusLabel.isSelectable = false
        plusLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(plusLabel)

        NSLayoutConstraint.activate([
            plusLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            plusLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        let gesture = NSClickGestureRecognizer(target: self, action: #selector(handleClick))
        addGestureRecognizer(gesture)
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dashLayer.frame = bounds
        dashLayer.path = CGPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), cornerWidth: 12, cornerHeight: 12, transform: nil)
        CATransaction.commit()
    }

    @objc private func handleClick() {
        onAdd?()
    }
}
