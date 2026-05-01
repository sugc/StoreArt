import AppKit

// MARK: - MainWindowController

class MainWindowController: NSWindowController, NSToolbarDelegate {

    private(set) var canvasController = CanvasController()
    private(set) var splitViewController: MainSplitViewController!

    private var navLabel: NSTextField?

    // MARK: - Init

    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1200, height: 800),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "StoreArt"
        window.minSize = NSSize(width: 900, height: 600)
        window.center()
        self.init(window: window)
        setupContent()
        setupToolbar()
        setupObservers()
    }

    // MARK: - Setup

    private func setupContent() {
        splitViewController = MainSplitViewController(canvasController: canvasController)
        window?.contentViewController = splitViewController
    }

    private func setupToolbar() {
        let toolbar = NSToolbar(identifier: "MainToolbar")
        toolbar.delegate = self
        toolbar.allowsUserCustomization = false
        toolbar.displayMode = .iconAndLabel
        window?.toolbar = toolbar
    }

    private func setupObservers() {
        canvasController.addCanvasListObserver(self) { [weak self] in
            self?.updateNavLabel()
        }
        canvasController.addCanvasObserver(self) { [weak self] in
            self?.updateNavLabel()
        }
        updateNavLabel()
    }

    private func updateNavLabel() {
        let size = canvasController.canvas.storeSize
        let index = canvasController.activeIndex + 1
        let total = canvasController.canvases.count
        navLabel?.stringValue = "\(size.displayName)  \(index)/\(total)"
    }

    // MARK: - NSToolbarDelegate

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [
            .addText, .addImage, .addDeviceFrame,
            .flexibleSpace, .space,
            .canvasNav, .addCanvas,
            .importTemplate, .exportTemplate,
            .exportImage
        ]
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [
            .addText, .addImage, .addDeviceFrame, .space,
            .flexibleSpace, .canvasNav, .flexibleSpace,
            .addCanvas, .space,
            .importTemplate, .exportTemplate, .space, .exportImage
        ]
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        switch itemIdentifier {
        case .addText:
            return makeToolbarItem(id: .addText, label: "文字", image: "textformat", action: #selector(addText))
        case .addImage:
            return makeToolbarItem(id: .addImage, label: "图片", image: "photo", action: #selector(addImage))
        case .addDeviceFrame:
            return makeToolbarItem(id: .addDeviceFrame, label: "设备框", image: "iphone", action: #selector(addDeviceFrame))
        case .canvasNav:
            return makeCanvasNavItem()
        case .addCanvas:
            return makeToolbarItem(id: .addCanvas, label: "新画布", image: "plus.rectangle", action: #selector(addCanvasAction))
        case .importTemplate:
            return makeToolbarItem(id: .importTemplate, label: "导入模板", image: "square.and.arrow.down", action: #selector(importTemplate))
        case .exportTemplate:
            return makeToolbarItem(id: .exportTemplate, label: "导出模板", image: "square.and.arrow.up", action: #selector(exportTemplate))
        case .exportImage:
            return makeToolbarItem(id: .exportImage, label: "导出图片", image: "arrow.down.doc", action: #selector(exportImage))
        default:
            return nil
        }
    }

    // MARK: - Toolbar item factories

    private func makeToolbarItem(id: NSToolbarItem.Identifier, label: String, image: String, action: Selector) -> NSToolbarItem {
        let item = NSToolbarItem(itemIdentifier: id)
        item.label = label
        item.image = NSImage(systemSymbolName: image, accessibilityDescription: label)
        item.action = action
        item.target = self
        return item
    }

    private func makeCanvasNavItem() -> NSToolbarItem {
        let item = NSToolbarItem(itemIdentifier: .canvasNav)
        item.label = "画布"

        let prevBtn = NSButton(title: "", image: NSImage(systemSymbolName: "chevron.left", accessibilityDescription: "上一个")!, target: self, action: #selector(prevCanvas))
        prevBtn.bezelStyle = .inline
        prevBtn.isBordered = false

        let label = NSTextField(labelWithString: "")
        label.alignment = .center
        label.font = NSFont.systemFont(ofSize: 12)
        label.textColor = .labelColor
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        navLabel = label

        let nextBtn = NSButton(title: "", image: NSImage(systemSymbolName: "chevron.right", accessibilityDescription: "下一个")!, target: self, action: #selector(nextCanvas))
        nextBtn.bezelStyle = .inline
        nextBtn.isBordered = false

        let stack = NSStackView(views: [prevBtn, label, nextBtn])
        stack.orientation = .horizontal
        stack.spacing = 6
        stack.alignment = .centerY
        label.widthAnchor.constraint(greaterThanOrEqualToConstant: 220).isActive = true

        item.view = stack
        stack.widthAnchor.constraint(greaterThanOrEqualToConstant: 280).isActive = true
        return item
    }

    // MARK: - Toolbar Actions

    @objc private func addText() {
        canvasController.addElement(TextElement())
    }

    @objc private func addImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            let el = ImageElement()
            el.imagePath = url.path
            self?.canvasController.addElement(el)
        }
    }

    @objc private func addDeviceFrame() {
        canvasController.addElement(DeviceFrameElement())
    }

    @objc private func addCanvasAction() {
        canvasController.addCanvas()
    }

    @objc private func prevCanvas() {
        canvasController.selectCanvas(at: canvasController.activeIndex - 1)
    }

    @objc private func nextCanvas() {
        canvasController.selectCanvas(at: canvasController.activeIndex + 1)
    }

    @objc func importTemplate() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            do {
                let tmpl = try Template.load(from: url)
                self?.canvasController.loadTemplate(tmpl, templateDir: url.deletingLastPathComponent())
            } catch {
                self?.showError(error)
            }
        }
    }

    @objc func exportTemplate() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "template.storeart"
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try self?.canvasController.exportTemplate(to: url)
            } catch {
                self?.showError(error)
            }
        }
    }

    @objc func exportImage() {
        ExportController(canvasController: canvasController).showExportPanel(from: window!)
    }

    @objc func batchExport() {
        ExportController(canvasController: canvasController).showBatchExportPanel(from: window!)
    }

    func deleteSelectedElement() { canvasController.deleteSelected() }
    func bringToFront()          { canvasController.bringSelectedToFront() }
    func sendToBack()            { canvasController.sendSelectedToBack() }
    func align(_ d: AlignmentDirection) { canvasController.alignSelected(d) }

    private func showError(_ error: Error) {
        let alert = NSAlert(error: error)
        alert.runModal()
    }
}

// MARK: - Toolbar identifiers

extension NSToolbarItem.Identifier {
    static let addText        = NSToolbarItem.Identifier("addText")
    static let addImage       = NSToolbarItem.Identifier("addImage")
    static let addDeviceFrame = NSToolbarItem.Identifier("addDeviceFrame")
    static let canvasNav      = NSToolbarItem.Identifier("canvasNav")
    static let addCanvas      = NSToolbarItem.Identifier("addCanvas")
    static let importTemplate = NSToolbarItem.Identifier("importTemplate")
    static let exportTemplate = NSToolbarItem.Identifier("exportTemplate")
    static let exportImage    = NSToolbarItem.Identifier("exportImage")
}

// MARK: - Alignment direction

enum AlignmentDirection {
    case left, centerH, right, top, centerV, bottom
}
