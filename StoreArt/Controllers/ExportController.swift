import AppKit

// MARK: - ExportController

class ExportController {

    private let canvasController: CanvasController
    private let renderer = CanvasRenderer()

    init(canvasController: CanvasController) {
        self.canvasController = canvasController
    }

    // MARK: - Single export

    func showExportPanel(from window: NSWindow) {
        let canvas = canvasController.canvas
        let size = canvas.storeSize
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "\(size.filenameStem).png"
        panel.prompt = "导出"
        panel.message = "导出 \(size.displayName) 上架图"

        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url, let self = self else { return }
            do {
                try self.renderer.exportPNG(
                    canvas: canvas,
                    size: size,
                    to: url,
                    templateDir: self.canvasController.templateDirectory
                )
                NSWorkspace.shared.activateFileViewerSelecting([url])
            } catch {
                DispatchQueue.main.async {
                    NSAlert(error: error).beginSheetModal(for: window)
                }
            }
        }
    }

    // MARK: - Batch export

    func showBatchExportPanel(from window: NSWindow) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "选择导出目录"
        panel.message = "选择批量导出目标目录"

        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let dir = panel.url, let self = self else { return }
            self.batchExport(sizes: ConfigStore.shared.sizes, outputDir: dir, from: window)
        }
    }

    private func batchExport(sizes: [StoreSizeConfig], outputDir: URL, from window: NSWindow) {
        let templateDir = canvasController.templateDirectory
        let currentCanvas = canvasController.canvas

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            var exported: [URL] = []
            var errors: [String] = []

            for size in sizes {
                var canvas = currentCanvas
                canvas.storeSize = size
                let url = outputDir.appendingPathComponent("\(size.filenameStem).png")
                do {
                    try self.renderer.exportPNG(canvas: canvas, size: size, to: url, templateDir: templateDir)
                    exported.append(url)
                } catch {
                    errors.append("\(size.displayName): \(error.localizedDescription)")
                }
            }

            DispatchQueue.main.async {
                if errors.isEmpty {
                    let alert = NSAlert()
                    alert.messageText = "导出成功"
                    alert.informativeText = "已导出 \(exported.count) 张图片到:\n\(outputDir.path)"
                    alert.addButton(withTitle: "在 Finder 中显示")
                    alert.addButton(withTitle: "确定")
                    alert.beginSheetModal(for: window) { r in
                        if r == .alertFirstButtonReturn {
                            NSWorkspace.shared.activateFileViewerSelecting(exported)
                        }
                    }
                } else {
                    let alert = NSAlert()
                    alert.messageText = "部分导出失败"
                    alert.informativeText = "成功 \(exported.count) 张，失败:\n" + errors.joined(separator: "\n")
                    alert.runModal()
                }
            }
        }
    }
}
