import AppKit

// MARK: - MainSplitViewController
// Three-panel layout: Sidebar | Canvas | Inspector

class MainSplitViewController: NSSplitViewController {

    private let canvasController: CanvasController
    private(set) var canvasView: CanvasView!
    private(set) var sidebarVC: SidebarViewController!
    private(set) var inspectorVC: InspectorViewController!

    init(canvasController: CanvasController) {
        self.canvasController = canvasController
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        splitView.isVertical = true
        splitView.dividerStyle = .thin

        // Sidebar (left)
        sidebarVC = SidebarViewController(canvasController: canvasController)
        let sidebarItem = NSSplitViewItem(viewController: sidebarVC)
        sidebarItem.minimumThickness = 200
        sidebarItem.maximumThickness = 280
        sidebarItem.preferredThicknessFraction = 0.18
        addSplitViewItem(sidebarItem)

        // Canvas (center)
        let canvasContainerVC = CanvasContainerViewController(canvasController: canvasController)
        canvasView = canvasContainerVC.canvasView
        let canvasItem = NSSplitViewItem(viewController: canvasContainerVC)
        canvasItem.minimumThickness = 400
        addSplitViewItem(canvasItem)

        // Inspector (right)
        inspectorVC = InspectorViewController(canvasController: canvasController)
        let inspectorItem = NSSplitViewItem(viewController: inspectorVC)
        inspectorItem.minimumThickness = 240
        inspectorItem.maximumThickness = 300
        inspectorItem.preferredThicknessFraction = 0.20
        addSplitViewItem(inspectorItem)
    }
}

// MARK: - CanvasContainerViewController
// Wraps CanvasView in a scroll view with a checkerboard background.

class CanvasContainerViewController: NSViewController {

    let canvasController: CanvasController
    private(set) var canvasView: CanvasView!
    private var scrollView: NSScrollView!

    init(canvasController: CanvasController) {
        self.canvasController = canvasController
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        view = NSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor(white: 0.18, alpha: 1).cgColor
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        scrollView = NSScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.backgroundColor = NSColor(white: 0.18, alpha: 1)
        scrollView.drawsBackground = true
        view.addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        canvasView = CanvasView(canvasController: canvasController)
        scrollView.documentView = canvasView

        // Observe canvas size changes to update canvasView frame
        canvasController.onCanvasChanged = { [weak self] in
            self?.updateCanvasSize()
        }
        updateCanvasSize()
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        updateCanvasSize()
    }

    private func updateCanvasSize() {
        let pixelSize = canvasController.canvas.storeSize.pixelSize
        let aspect = pixelSize.width / pixelSize.height
        let available = scrollView.contentSize

        // Fit canvas to available area with 40px padding
        let padding: CGFloat = 40
        let maxW = available.width - padding * 2
        let maxH = available.height - padding * 2
        var displayW = maxW
        var displayH = displayW / aspect
        if displayH > maxH {
            displayH = maxH
            displayW = displayH * aspect
        }
        displayW = max(displayW, 200)
        displayH = max(displayH, 200)

        let origin = CGPoint(
            x: max((available.width - displayW) / 2, padding),
            y: max((available.height - displayH) / 2, padding)
        )

        canvasView.frame = CGRect(origin: origin, size: CGSize(width: displayW, height: displayH))
        canvasView.displayScale = pixelSize.width / displayW
        canvasView.needsDisplay = true
    }
}
