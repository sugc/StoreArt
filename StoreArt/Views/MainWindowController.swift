import AppKit

// MARK: - CanvasController (forward declaration interface)
// Full implementation is in Controllers/CanvasController.swift

// MARK: - MainWindowController

class MainWindowController: NSWindowController, NSToolbarDelegate {

    private(set) var canvasController = CanvasController()
    private(set) var splitViewController: MainSplitViewController!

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

    // MARK: - NSToolbarDelegate

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [
            .addText, .addImage, .addDeviceFrame,
            .flexibleSpace, .space,
            .toggleFrameStyle, .sizeSelector,
            .importTemplate, .exportTemplate,
            .exportImage
        ]
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.addText, .addImage, .addDeviceFrame, .space,
         .toggleFrameStyle, .space,
         .sizeSelector, .flexibleSpace,
         .importTemplate, .exportTemplate, .space, .exportImage]
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        switch itemIdentifier {
        case .addText:
            return makeToolbarItem(id: .addText, label: "文字", image: "textformat", action: #selector(addText))
        case .addImage:
            return makeToolbarItem(id: .addImage, label: "图片", image: "photo", action: #selector(addImage))
        case .addDeviceFrame:
            return makeToolbarItem(id: .addDeviceFrame, label: "设备框", image: "iphone", action: #selector(addDeviceFrame))
        case .toggleFrameStyle:
            return makeSegmentedItem()
        case .sizeSelector:
            return makeSizeSelectorItem()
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

    private func makeSegmentedItem() -> NSToolbarItem {
        let item = NSToolbarItem(itemIdentifier: .toggleFrameStyle)
        item.label = "边框风格"
        let seg = NSSegmentedControl(labels: ["2D", "3D"], trackingMode: .selectOne, target: self, action: #selector(frameStyleChanged(_:)))
        seg.selectedSegment = 0
        seg.controlSize = .regular
        item.view = seg
        return item
    }

    private func makeSizeSelectorItem() -> NSToolbarItem {
        let item = NSToolbarItem(itemIdentifier: .sizeSelector)
        item.label = "尺寸"
        let popup = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 200, height: 28))
        for size in StoreSize.appleGroup + StoreSize.androidGroup {
            popup.addItem(withTitle: size.displayName)
            popup.lastItem?.representedObject = size
        }
        popup.action = #selector(sizeChanged(_:))
        popup.target = self
        item.view = popup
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

    @objc private func frameStyleChanged(_ sender: NSSegmentedControl) {
        let style: FrameStyle = sender.selectedSegment == 0 ? .flat2D : .perspective3D
        canvasController.setFrameStyleForSelected(style)
    }

    @objc private func sizeChanged(_ sender: NSPopUpButton) {
        guard let size = sender.selectedItem?.representedObject as? StoreSize else { return }
        canvasController.setSize(size)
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

    func deleteSelectedElement() {
        canvasController.deleteSelected()
    }

    func bringToFront() {
        canvasController.bringSelectedToFront()
    }

    func sendToBack() {
        canvasController.sendSelectedToBack()
    }

    func align(_ alignment: AlignmentDirection) {
        canvasController.alignSelected(alignment)
    }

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
    static let toggleFrameStyle = NSToolbarItem.Identifier("toggleFrameStyle")
    static let sizeSelector   = NSToolbarItem.Identifier("sizeSelector")
    static let importTemplate = NSToolbarItem.Identifier("importTemplate")
    static let exportTemplate = NSToolbarItem.Identifier("exportTemplate")
    static let exportImage    = NSToolbarItem.Identifier("exportImage")
}

// MARK: - Alignment direction

enum AlignmentDirection {
    case left, centerH, right, top, centerV, bottom
}
