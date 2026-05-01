import AppKit

// MARK: - MainSplitViewController
// Two-panel layout: DevicePicker (left) | CanvasGrid (right)

class MainSplitViewController: NSSplitViewController {

    private let canvasController: CanvasController
    private(set) var devicePickerVC: DevicePickerViewController!
    private(set) var canvasGridVC: CanvasGridViewController!

    init(canvasController: CanvasController) {
        self.canvasController = canvasController
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        splitView.isVertical = true
        splitView.dividerStyle = .thin

        devicePickerVC = DevicePickerViewController(canvasController: canvasController)
        let leftItem = NSSplitViewItem(viewController: devicePickerVC)
        leftItem.minimumThickness = 140
        leftItem.maximumThickness = 200
        leftItem.preferredThicknessFraction = 0.14
        addSplitViewItem(leftItem)

        canvasGridVC = CanvasGridViewController(canvasController: canvasController)
        let rightItem = NSSplitViewItem(viewController: canvasGridVC)
        rightItem.minimumThickness = 400
        addSplitViewItem(rightItem)
    }
}
