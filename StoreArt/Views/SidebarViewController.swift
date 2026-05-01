import AppKit

// MARK: - DevicePickerViewController
// Left panel: scrollable list of DeviceModelEntry with async 3D thumbnails.

class DevicePickerViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {

    private let canvasController: CanvasController
    private var tableView: NSTableView!
    private let renderer = Frame3DRenderer()
    private var thumbnailCache: [String: NSImage] = [:]   // keyed by modelName

    private var entries: [DeviceModelEntry] {
        ConfigStore.shared.deviceEntries(for: canvasController.canvas.storeSize)
    }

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
        tableView.headerView = nil
        tableView.backgroundColor = .clear
        tableView.rowHeight = 80
        tableView.intercellSpacing = NSSize(width: 0, height: 2)
        if #available(macOS 12.0, *) {
            tableView.style = .sourceList
        }

        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("entry"))
        col.isEditable = false
        tableView.addTableColumn(col)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.action = #selector(entrySelected)

        scrollView.documentView = tableView
        view = scrollView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        canvasController.addCanvasObserver(self) { [weak self] in
            self?.tableView.reloadData()
        }
        canvasController.addCanvasListObserver(self) { [weak self] in
            self?.tableView.reloadData()
        }
    }

    // MARK: - Actions

    @objc private func entrySelected() {
        let row = tableView.selectedRow
        guard row >= 0, row < entries.count else { return }
        canvasController.applyDeviceVariant(modelName: entries[row].modelName)
    }

    // MARK: - NSTableViewDataSource

    func numberOfRows(in tableView: NSTableView) -> Int { entries.count }

    // MARK: - NSTableViewDelegate

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("EntryCell")
        var cell = tableView.makeView(withIdentifier: id, owner: nil) as? DeviceEntryCellView
        if cell == nil {
            cell = DeviceEntryCellView()
            cell?.identifier = id
        }
        let entry = entries[row]
        cell?.configure(entry: entry, thumbnail: thumbnailCache[entry.modelName])
        if thumbnailCache[entry.modelName] == nil { loadThumbnail(for: row) }
        return cell
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat { 80 }

    // MARK: - Async thumbnail

    private func loadThumbnail(for row: Int) {
        guard row < entries.count else { return }
        let entry = entries[row]
        let modelName = entry.modelName
        let isPortrait = entry.isPortrait
        let size = isPortrait ? CGSize(width: 36, height: 64) : CGSize(width: 72, height: 46)

        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self else { return }
            let image = self.renderer.render(
                modelName: modelName,
                screenImage: nil,
                tiltAngle: 10, elevationAngle: -5, rollAngle: 0,
                size: size
            )
            DispatchQueue.main.async {
                self.thumbnailCache[modelName] = image
                guard row < self.entries.count, self.entries[row].modelName == modelName else { return }
                self.tableView.reloadData(
                    forRowIndexes: IndexSet(integer: row),
                    columnIndexes: IndexSet(integer: 0)
                )
            }
        }
    }
}

// MARK: - DeviceEntryCellView

private class DeviceEntryCellView: NSTableCellView {

    private let thumbView  = NSImageView()
    private let nameLabel  = NSTextField(labelWithString: "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        thumbView.imageScaling = .scaleProportionallyUpOrDown
        thumbView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(thumbView)

        nameLabel.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nameLabel)

        NSLayoutConstraint.activate([
            thumbView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            thumbView.centerYAnchor.constraint(equalTo: centerYAnchor),
            thumbView.widthAnchor.constraint(equalToConstant: 44),
            thumbView.heightAnchor.constraint(equalToConstant: 68),

            nameLabel.leadingAnchor.constraint(equalTo: thumbView.trailingAnchor, constant: 8),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            nameLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    func configure(entry: DeviceModelEntry, thumbnail: NSImage?) {
        thumbView.image = thumbnail
        nameLabel.stringValue = entry.title
    }
}
