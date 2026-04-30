import AppKit

class AppDelegate: NSObject, NSApplicationDelegate {

    private var mainWindowController: MainWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()
        showMainWindow()
    }

    func applicationWillTerminate(_ notification: Notification) {}

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    // MARK: - Window

    private func showMainWindow() {
        let wc = MainWindowController()
        wc.showWindow(nil)
        mainWindowController = wc
    }

    // MARK: - Menu

    private func setupMenuBar() {
        let mainMenu = NSMenu()

        // App menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu
        appMenu.addItem(withTitle: "关于 StoreArt", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 StoreArt", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        // File menu
        let fileMenuItem = NSMenuItem(title: "文件", action: nil, keyEquivalent: "")
        mainMenu.addItem(fileMenuItem)
        let fileMenu = NSMenu(title: "文件")
        fileMenuItem.submenu = fileMenu
        fileMenu.addItem(withTitle: "新建画布", action: #selector(newCanvas), keyEquivalent: "n")
        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: "导入模板...", action: #selector(importTemplate), keyEquivalent: "o")
        fileMenu.addItem(withTitle: "导出模板...", action: #selector(exportTemplate), keyEquivalent: "s")
        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: "导出图片...", action: #selector(exportImage), keyEquivalent: "e")
        fileMenu.addItem(withTitle: "批量导出...", action: #selector(batchExport), keyEquivalent: "E")

        // Edit menu
        let editMenuItem = NSMenuItem(title: "编辑", action: nil, keyEquivalent: "")
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "编辑")
        editMenuItem.submenu = editMenu
        editMenu.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "重做", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "删除", action: #selector(deleteElement), keyEquivalent: "")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "全选", action: #selector(NSApplication.shared.sendAction(_:to:from:)), keyEquivalent: "a")

        // Arrange menu
        let arrangeMenuItem = NSMenuItem(title: "排列", action: nil, keyEquivalent: "")
        mainMenu.addItem(arrangeMenuItem)
        let arrangeMenu = NSMenu(title: "排列")
        arrangeMenuItem.submenu = arrangeMenu
        arrangeMenu.addItem(withTitle: "置于顶层", action: #selector(bringToFront), keyEquivalent: "")
        arrangeMenu.addItem(withTitle: "置于底层", action: #selector(sendToBack), keyEquivalent: "")
        arrangeMenu.addItem(.separator())
        let alignItem = NSMenuItem(title: "对齐", action: nil, keyEquivalent: "")
        arrangeMenu.addItem(alignItem)
        let alignMenu = NSMenu(title: "对齐")
        alignItem.submenu = alignMenu
        alignMenu.addItem(withTitle: "左对齐", action: #selector(alignLeft), keyEquivalent: "")
        alignMenu.addItem(withTitle: "水平居中", action: #selector(alignCenterH), keyEquivalent: "")
        alignMenu.addItem(withTitle: "右对齐", action: #selector(alignRight), keyEquivalent: "")
        alignMenu.addItem(.separator())
        alignMenu.addItem(withTitle: "顶对齐", action: #selector(alignTop), keyEquivalent: "")
        alignMenu.addItem(withTitle: "垂直居中", action: #selector(alignCenterV), keyEquivalent: "")
        alignMenu.addItem(withTitle: "底对齐", action: #selector(alignBottom), keyEquivalent: "")

        // Window menu
        let windowMenuItem = NSMenuItem(title: "窗口", action: nil, keyEquivalent: "")
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "窗口")
        windowMenuItem.submenu = windowMenu
        windowMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.miniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "缩放", action: #selector(NSWindow.zoom(_:)), keyEquivalent: "")

        NSApplication.shared.mainMenu = mainMenu
        NSApplication.shared.windowsMenu = windowMenu
    }

    // MARK: - Actions (forwarded to first responder)

    @objc private func newCanvas() {
        mainWindowController?.canvasController.newCanvas()
    }

    @objc private func importTemplate() {
        mainWindowController?.importTemplate()
    }

    @objc private func exportTemplate() {
        mainWindowController?.exportTemplate()
    }

    @objc private func exportImage() {
        mainWindowController?.exportImage()
    }

    @objc private func batchExport() {
        mainWindowController?.batchExport()
    }

    @objc private func deleteElement() {
        mainWindowController?.deleteSelectedElement()
    }

    @objc private func bringToFront() {
        mainWindowController?.bringToFront()
    }

    @objc private func sendToBack() {
        mainWindowController?.sendToBack()
    }

    @objc private func alignLeft() {
        mainWindowController?.align(.left)
    }

    @objc private func alignCenterH() {
        mainWindowController?.align(.centerH)
    }

    @objc private func alignRight() {
        mainWindowController?.align(.right)
    }

    @objc private func alignTop() {
        mainWindowController?.align(.top)
    }

    @objc private func alignCenterV() {
        mainWindowController?.align(.centerV)
    }

    @objc private func alignBottom() {
        mainWindowController?.align(.bottom)
    }
}
