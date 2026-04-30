import AppKit

// MARK: - SidebarViewController
// Left panel: size selector (NSOutlineView) + layer list (NSTableView) + template thumbnails

class SidebarViewController: NSViewController {

    private let canvasController: CanvasController
    private var splitView: NSSplitView!
    private var sizeOutlineVC: SizeSelectorViewController!
    private var layerTableVC: LayerListViewController!

    init(canvasController: CanvasController) {
        self.canvasController = canvasController
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        view = NSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor(white: 0.14, alpha: 1).cgColor
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        splitView = NSSplitView()
        splitView.isVertical = false
        splitView.dividerStyle = .thin
        splitView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(splitView)
        NSLayoutConstraint.activate([
            splitView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            splitView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            splitView.topAnchor.constraint(equalTo: view.topAnchor),
            splitView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        sizeOutlineVC = SizeSelectorViewController(canvasController: canvasController)
        addChild(sizeOutlineVC)
        splitView.addArrangedSubview(sizeOutlineVC.view)

        layerTableVC = LayerListViewController(canvasController: canvasController)
        addChild(layerTableVC)
        splitView.addArrangedSubview(layerTableVC.view)

        splitView.setPosition(splitView.bounds.height * 0.45, ofDividerAt: 0)
    }
}

// MARK: - SizeSelectorViewController

class SizeSelectorViewController: NSViewController, NSOutlineViewDataSource, NSOutlineViewDelegate {

    private let canvasController: CanvasController
    private var outlineView: NSOutlineView!

    private let groups: [(name: String, sizes: [StoreSize])] = [
        ("Apple App Store", StoreSize.appleGroup),
        ("Google Play Store", StoreSize.androidGroup)
    ]

    init(canvasController: CanvasController) {
        self.canvasController = canvasController
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false

        outlineView = NSOutlineView()
        outlineView.headerView = nil
        outlineView.backgroundColor = .clear
        outlineView.indentationPerLevel = 14
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("size"))
        col.isEditable = false
        outlineView.addTableColumn(col)
        outlineView.outlineTableColumn = col
        outlineView.dataSource = self
        outlineView.delegate = self
        outlineView.target = self
        outlineView.action = #selector(sizeSelected)
        outlineView.floatsGroupRows = false

        scrollView.documentView = outlineView
        view = scrollView

        outlineView.reloadData()
        for i in 0..<groups.count { outlineView.expandItem(groups[i].name) }
    }

    @objc private func sizeSelected() {
        let row = outlineView.selectedRow
        guard row >= 0, let item = outlineView.item(atRow: row) as? StoreSize else { return }
        canvasController.setSize(item)
    }

    // MARK: - NSOutlineViewDataSource

    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        if item == nil { return groups.count }
        if let name = item as? String, let g = groups.first(where: { $0.name == name }) {
            return g.sizes.count
        }
        return 0
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        if item == nil { return groups[index].name }
        if let name = item as? String, let g = groups.first(where: { $0.name == name }) {
            return g.sizes[index]
        }
        return ""
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        item is String
    }

    // MARK: - NSOutlineViewDelegate

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        let cell = outlineView.makeView(withIdentifier: NSUserInterfaceItemIdentifier("cell"), owner: nil)
            as? NSTableCellView ?? NSTableCellView()
        cell.identifier = NSUserInterfaceItemIdentifier("cell")

        let textField = cell.textField ?? {
            let tf = NSTextField(labelWithString: "")
            tf.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(tf)
            NSLayoutConstraint.activate([
                tf.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
                tf.trailingAnchor.constraint(equalTo: cell.trailingAnchor),
                tf.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
            ])
            cell.textField = tf
            return tf
        }()

        if let name = item as? String {
            textField.stringValue = name
            textField.font = NSFont.boldSystemFont(ofSize: 11)
            textField.textColor = NSColor.secondaryLabelColor
        } else if let size = item as? StoreSize {
            textField.stringValue = size.displayName
            textField.font = NSFont.systemFont(ofSize: 12)
            textField.textColor = (size == canvasController.canvas.storeSize)
                ? NSColor.controlAccentColor : NSColor.labelColor
        }
        return cell
    }

    func outlineView(_ outlineView: NSOutlineView, shouldSelectItem item: Any) -> Bool {
        item is StoreSize
    }
}

// MARK: - LayerListViewController

class LayerListViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {

    private let canvasController: CanvasController
    private var tableView: NSTableView!

    init(canvasController: CanvasController) {
        self.canvasController = canvasController
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false

        tableView = NSTableView()
        tableView.headerView = {
            let hv = NSTableHeaderView()
            return hv
        }()
        tableView.backgroundColor = .clear
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("layer"))
        col.title = "图层"
        tableView.addTableColumn(col)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.action = #selector(layerSelected)
        tableView.registerForDraggedTypes([.string])

        scrollView.documentView = tableView

        // Add "图层" label
        let label = NSTextField(labelWithString: "图层列表")
        label.font = NSFont.boldSystemFont(ofSize: 11)
        label.textColor = .secondaryLabelColor
        label.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(label)
        container.addSubview(scrollView)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 8),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 6),
            scrollView.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 4),
            scrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        view = container

        canvasController.onCanvasChanged = { [weak self] in
            self?.tableView.reloadData()
        }
    }

    @objc private func layerSelected() {
        let row = tableView.selectedRow
        guard row >= 0 else { return }
        let elements = canvasController.canvas.sortedElements.reversed()
        let arr = Array(elements)
        if row < arr.count { canvasController.select(id: arr[row].id) }
    }

    // MARK: - NSTableViewDataSource

    func numberOfRows(in tableView: NSTableView) -> Int {
        canvasController.canvas.elements.count
    }

    func tableView(_ tableView: NSTableView, objectValueFor tableColumn: NSTableColumn?, row: Int) -> Any? {
        let elements = Array(canvasController.canvas.sortedElements.reversed())
        guard row < elements.count else { return nil }
        let el = elements[row]
        switch el.type {
        case .text:        return "T  \((el as? TextElement)?.text ?? "文字")"
        case .image:       return "🖼  图片"
        case .deviceFrame: return "📱  设备框"
        }
    }

    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        let item = NSPasteboardItem()
        item.setString("\(row)", forType: .string)
        return item
    }

    func tableView(_ tableView: NSTableView, validateDrop info: NSDraggingInfo, proposedRow row: Int, proposedDropOperation op: NSTableView.DropOperation) -> NSDragOperation {
        tableView.setDropRow(row, dropOperation: .above)
        return .move
    }

    func tableView(_ tableView: NSTableView, acceptDrop info: NSDraggingInfo, row: Int, dropOperation: NSTableView.DropOperation) -> Bool {
        guard let str = info.draggingPasteboard.string(forType: .string),
              let from = Int(str) else { return false }
        let elements = Array(canvasController.canvas.sortedElements.reversed())
        guard from < elements.count else { return false }
        let el = elements[from]
        let newZIndex = elements.count - row
        canvasController.setZIndex(id: el.id, zIndex: newZIndex)
        return true
    }
}
