import AppKit

// MARK: - CanvasController
// Manages canvas state, selection, undo/redo, and notifies observers on changes.

class CanvasController: NSObject {

    // MARK: - State

    private(set) var canvas: Canvas {
        didSet { onCanvasChanged?() }
    }

    private(set) var selectedElementID: UUID? {
        didSet { onSelectionChanged?(selectedElementID) }
    }

    var templateDirectory: URL?

    // MARK: - Callbacks (set by views)

    var onCanvasChanged: (() -> Void)?
    var onSelectionChanged: ((UUID?) -> Void)?

    // MARK: - Undo

    let undoManager: UndoManager = UndoManager()

    // MARK: - Init

    override init() {
        canvas = Canvas(storeSize: .iphone67)
        super.init()
        canvas.background = .gradient(colors: ["#1A73E8", "#0D47A1"], angle: 135)
    }

    // MARK: - Canvas operations

    func newCanvas() {
        recordUndo("新建画布")
        canvas = Canvas(storeSize: canvas.storeSize)
        canvas.background = .gradient(colors: ["#1A73E8", "#0D47A1"], angle: 135)
        selectedElementID = nil
    }

    func setSize(_ size: StoreSize) {
        guard size != canvas.storeSize else { return }
        recordUndo("更改尺寸")
        canvas.storeSize = size
    }

    func setBackground(_ config: BackgroundConfig) {
        recordUndo("更改背景")
        canvas.background = config
    }

    // MARK: - Element operations

    func addElement(_ element: CanvasElement) {
        recordUndo("添加元素")
        canvas.addElement(element)
        selectedElementID = element.id
    }

    func deleteSelected() {
        guard let id = selectedElementID else { return }
        recordUndo("删除元素")
        canvas.removeElement(id: id)
        selectedElementID = nil
    }

    func select(id: UUID?) {
        selectedElementID = id
    }

    func updateElement(id: UUID, transform: (CanvasElement) -> Void) {
        guard let idx = canvas.elementWrappers.firstIndex(where: { $0.element.id == id }) else { return }
        recordUndo("修改元素")
        transform(canvas.elementWrappers[idx].element)
        onCanvasChanged?()
        onSelectionChanged?(selectedElementID)
    }

    func moveElement(id: UUID, deltaX: Double, deltaY: Double) {
        guard let idx = canvas.elementWrappers.firstIndex(where: { $0.element.id == id }) else { return }
        canvas.elementWrappers[idx].element.frame.x += deltaX
        canvas.elementWrappers[idx].element.frame.y += deltaY
        onCanvasChanged?()
    }

    func resizeElement(id: UUID, handlePosition: HandlePosition, deltaX: Double, deltaY: Double) {
        guard let idx = canvas.elementWrappers.firstIndex(where: { $0.element.id == id }) else { return }
        let el = canvas.elementWrappers[idx].element
        if handlePosition.affectsLeft {
            el.frame.x += deltaX
            el.frame.width = max(0.02, el.frame.width - deltaX)
        }
        if handlePosition.affectsRight {
            el.frame.width = max(0.02, el.frame.width + deltaX)
        }
        if handlePosition.affectsTop {
            el.frame.y += deltaY
            el.frame.height = max(0.02, el.frame.height - deltaY)
        }
        if handlePosition.affectsBottom {
            el.frame.height = max(0.02, el.frame.height + deltaY)
        }
        onCanvasChanged?()
    }

    func setZIndex(id: UUID, zIndex: Int) {
        recordUndo("调整图层顺序")
        canvas.moveElement(id: id, toZIndex: zIndex)
    }

    func setFrameStyleForSelected(_ style: FrameStyle) {
        guard let id = selectedElementID else { return }
        updateElement(id: id) { ($0 as? DeviceFrameElement)?.frameStyle = style }
    }

    // MARK: - Arrange

    func bringSelectedToFront() {
        guard let id = selectedElementID else { return }
        let maxZ = canvas.elements.map(\.zIndex).max() ?? 0
        recordUndo("置于顶层")
        canvas.moveElement(id: id, toZIndex: maxZ + 1)
    }

    func sendSelectedToBack() {
        guard let id = selectedElementID else { return }
        let minZ = canvas.elements.map(\.zIndex).min() ?? 0
        recordUndo("置于底层")
        canvas.moveElement(id: id, toZIndex: minZ - 1)
    }

    func alignSelected(_ direction: AlignmentDirection) {
        guard let id = selectedElementID else { return }
        recordUndo("对齐")
        updateElement(id: id) { el in
            switch direction {
            case .left:    el.frame.x = 0
            case .right:   el.frame.x = 1 - el.frame.width
            case .centerH: el.frame.x = (1 - el.frame.width) / 2
            case .top:     el.frame.y = 0
            case .bottom:  el.frame.y = 1 - el.frame.height
            case .centerV: el.frame.y = (1 - el.frame.height) / 2
            }
        }
    }

    // MARK: - Template

    func loadTemplate(_ template: Template, templateDir: URL?) {
        recordUndo("导入模板")
        self.templateDirectory = templateDir
        if let first = template.canvases.first {
            canvas = first
        }
        selectedElementID = nil
    }

    func loadCanvas(_ c: Canvas) {
        recordUndo("切换画布")
        canvas = c
        selectedElementID = nil
    }

    func exportTemplate(to url: URL) throws {
        var tmpl = Template(name: "导出模板", sizes: [canvas.storeSize])
        tmpl.canvases = [canvas]
        try tmpl.save(to: url)
    }

    // MARK: - Undo helper

    private func recordUndo(_ name: String) {
        undoManager.registerUndo(withTarget: self) { [snapshot = canvas, selID = selectedElementID] target in
            target.canvas = snapshot
            target.selectedElementID = selID
        }
        undoManager.setActionName(name)
    }
}
