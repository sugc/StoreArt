import AppKit

class CanvasController: NSObject {

    // MARK: - State

    private(set) var canvases: [Canvas] = []
    private(set) var activeIndex: Int = 0

    var canvas: Canvas {
        get { canvases[activeIndex] }
        set { canvases[activeIndex] = newValue }
    }

    private(set) var selectedElementID: UUID? {
        didSet { notifySelectionChanged(selectedElementID) }
    }

    var templateDirectory: URL?

    // MARK: - Observers

    private var canvasObservers: [ObjectIdentifier: () -> Void] = [:]
    private var selectionObservers: [ObjectIdentifier: (UUID?) -> Void] = [:]
    private var canvasListObservers: [ObjectIdentifier: () -> Void] = [:]

    func addCanvasObserver(_ owner: AnyObject, _ callback: @escaping () -> Void) {
        canvasObservers[ObjectIdentifier(owner)] = callback
    }

    func addSelectionObserver(_ owner: AnyObject, _ callback: @escaping (UUID?) -> Void) {
        selectionObservers[ObjectIdentifier(owner)] = callback
    }

    func addCanvasListObserver(_ owner: AnyObject, _ callback: @escaping () -> Void) {
        canvasListObservers[ObjectIdentifier(owner)] = callback
    }

    func removeObservers(for owner: AnyObject) {
        let key = ObjectIdentifier(owner)
        canvasObservers.removeValue(forKey: key)
        selectionObservers.removeValue(forKey: key)
        canvasListObservers.removeValue(forKey: key)
    }

    private func notifyCanvasChanged() {
        canvasObservers.values.forEach { $0() }
    }

    private func notifySelectionChanged(_ id: UUID?) {
        selectionObservers.values.forEach { $0(id) }
    }

    private func notifyCanvasListChanged() {
        canvasListObservers.values.forEach { $0() }
    }

    // MARK: - Undo

    let undoManager = UndoManager()

    // MARK: - Init

    override init() {
        super.init()
        canvases = [makeDefaultCanvas(size: ConfigStore.shared.defaultSize)]
    }

    private func makeDefaultCanvas(size: StoreSizeConfig) -> Canvas {
        var c = Canvas(storeSize: size)
        c.background = .gradient(colors: ["#1A73E8", "#0D47A1"], angle: 135)
        c.addElement(DeviceFrameElement())
        return c
    }

    // MARK: - Canvas list operations

    func addCanvas(size: StoreSizeConfig? = nil) {
        recordUndoForList("添加画布")
        let newCanvas = makeDefaultCanvas(size: size ?? canvas.storeSize)
        canvases.append(newCanvas)
        activeIndex = canvases.count - 1
        selectedElementID = nil
        notifyCanvasListChanged()
        notifyCanvasChanged()
    }

    func removeCanvas(at index: Int) {
        guard canvases.count > 1 else { return }
        recordUndoForList("删除画布")
        canvases.remove(at: index)
        if activeIndex >= canvases.count { activeIndex = canvases.count - 1 }
        selectedElementID = nil
        notifyCanvasListChanged()
        notifyCanvasChanged()
    }

    func selectCanvas(at index: Int) {
        guard index >= 0, index < canvases.count, index != activeIndex else { return }
        activeIndex = index
        selectedElementID = nil
        notifyCanvasListChanged()
        notifyCanvasChanged()
    }

    // MARK: - Canvas operations

    func newCanvas() {
        addCanvas()
    }

    func setSize(_ size: StoreSizeConfig) {
        guard size != canvas.storeSize else { return }
        recordUndo("更改尺寸")
        canvas.storeSize = size
        notifyCanvasChanged()
    }

    func setBackground(_ config: BackgroundConfig) {
        recordUndo("更改背景")
        canvas.background = config
        notifyCanvasChanged()
    }

    // MARK: - Element operations

    func addElement(_ element: CanvasElement) {
        recordUndo("添加元素")
        if element is DeviceFrameElement,
           let existingID = canvas.elements.first(where: { $0 is DeviceFrameElement })?.id {
            canvas.removeElement(id: existingID)
        }
        canvas.addElement(element)
        notifyCanvasChanged()
        selectedElementID = element.id
    }

    func deleteSelected() {
        guard let id = selectedElementID else { return }
        recordUndo("删除元素")
        canvas.removeElement(id: id)
        selectedElementID = nil
        notifyCanvasChanged()
    }

    func select(id: UUID?) {
        selectedElementID = id
    }

    func updateElement(id: UUID, transform: (CanvasElement) -> Void) {
        guard let idx = canvas.elementWrappers.firstIndex(where: { $0.element.id == id }) else { return }
        recordUndo("修改元素")
        transform(canvas.elementWrappers[idx].element)
        notifyCanvasChanged()
        notifySelectionChanged(selectedElementID)
    }

    func moveElement(id: UUID, deltaX: Double, deltaY: Double) {
        guard let idx = canvas.elementWrappers.firstIndex(where: { $0.element.id == id }) else { return }
        canvas.elementWrappers[idx].element.frame.x += deltaX
        canvas.elementWrappers[idx].element.frame.y += deltaY
        notifyCanvasChanged()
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
        notifyCanvasChanged()
    }

    func setZIndex(id: UUID, zIndex: Int) {
        recordUndo("调整图层顺序")
        canvas.moveElement(id: id, toZIndex: zIndex)
        notifyCanvasChanged()
    }

    // MARK: - Arrange

    func bringSelectedToFront() {
        guard let id = selectedElementID else { return }
        let maxZ = canvas.elements.map(\.zIndex).max() ?? 0
        recordUndo("置于顶层")
        canvas.moveElement(id: id, toZIndex: maxZ + 1)
        notifyCanvasChanged()
    }

    func sendSelectedToBack() {
        guard let id = selectedElementID else { return }
        let minZ = canvas.elements.map(\.zIndex).min() ?? 0
        recordUndo("置于底层")
        canvas.moveElement(id: id, toZIndex: minZ - 1)
        notifyCanvasChanged()
    }

    func alignSelected(_ direction: AlignmentDirection) {
        guard let id = selectedElementID else { return }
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

    // MARK: - Device variant

    func applyDeviceVariant(modelName: String) {
        if let el = canvas.elements.first(where: { $0 is DeviceFrameElement }) as? DeviceFrameElement {
            updateElement(id: el.id) { element in
                guard let frame = element as? DeviceFrameElement else { return }
                frame.modelName = modelName
            }
        } else {
            addElement(DeviceFrameElement(modelName: modelName))
        }
    }

    // MARK: - Live interaction (drag / scroll)

    // Records one undo entry capturing the device element's angles + position before the interaction.
    func beginDeviceInteraction(canvasIndex: Int) {
        guard canvases.indices.contains(canvasIndex),
              let el = canvases[canvasIndex].elements.first(where: { $0 is DeviceFrameElement }) as? DeviceFrameElement
        else { return }
        let id   = el.id
        let tilt = el.tiltAngle
        let elev = el.elevationAngle
        let roll = el.rollAngle
        let fx   = el.frame.x
        let fy   = el.frame.y
        let fw   = el.frame.width
        let fh   = el.frame.height
        undoManager.registerUndo(withTarget: self) { target in
            guard target.canvases.indices.contains(canvasIndex),
                  let ue = target.canvases[canvasIndex].elements.first(where: { $0.id == id }) as? DeviceFrameElement
            else { return }
            ue.tiltAngle      = tilt
            ue.elevationAngle = elev
            ue.rollAngle      = roll
            ue.frame.x        = fx
            ue.frame.y        = fy
            ue.frame.width    = fw
            ue.frame.height   = fh
            target.notifyCanvasChanged()
        }
        undoManager.setActionName("调整模型")
    }

    // Live rotation — no undo recording; call beginDeviceInteraction once before the gesture.
    func rotateLive(canvasIndex: Int, deltaTilt: Double, deltaElev: Double) {
        guard canvases.indices.contains(canvasIndex),
              let el = canvases[canvasIndex].elements.first(where: { $0 is DeviceFrameElement }) as? DeviceFrameElement
        else { return }
        el.tiltAngle      = max(-80, min(80, el.tiltAngle      + deltaTilt))
        el.elevationAngle = max(-60, min(60, el.elevationAngle + deltaElev))
        notifyCanvasChanged()
    }

    // Mutate-only variants: no notifyCanvasChanged(), so no observer cascade fires.
    // Use these during interactive drag; call broadcastChange() when interaction ends.
    func rotateDirect(canvasIndex: Int, deltaTilt: Double, deltaElev: Double) {
        guard canvases.indices.contains(canvasIndex),
              let el = canvases[canvasIndex].elements.first(where: { $0 is DeviceFrameElement }) as? DeviceFrameElement
        else { return }
        el.tiltAngle      = max(-80, min(80, el.tiltAngle      + deltaTilt))
        el.elevationAngle = max(-60, min(60, el.elevationAngle + deltaElev))
    }

    func panDirect(canvasIndex: Int, normDX: Double, normDY: Double) {
        guard canvases.indices.contains(canvasIndex),
              let el = canvases[canvasIndex].elements.first(where: { $0 is DeviceFrameElement }) as? DeviceFrameElement
        else { return }
        el.frame.x += normDX
        el.frame.y += normDY
    }

    // Notify all observers after a batch of Direct mutations.
    func scaleDirect(canvasIndex: Int, factor: Double) {
        guard canvases.indices.contains(canvasIndex),
              let el = canvases[canvasIndex].elements.first(where: { $0 is DeviceFrameElement }) as? DeviceFrameElement
        else { return }
        let cx = el.frame.x + el.frame.width  / 2
        let cy = el.frame.y + el.frame.height / 2
        el.frame.width  = max(0.05, el.frame.width  * factor)
        el.frame.height = max(0.05, el.frame.height * factor)
        el.frame.x = cx - el.frame.width  / 2
        el.frame.y = cy - el.frame.height / 2
    }

    func broadcastChange() { notifyCanvasChanged() }

    func moveElementDirect(id: UUID, deltaX: Double, deltaY: Double) {
        guard let idx = canvas.elementWrappers.firstIndex(where: { $0.element.id == id }) else { return }
        canvas.elementWrappers[idx].element.frame.x += deltaX
        canvas.elementWrappers[idx].element.frame.y += deltaY
    }

    func resizeElementDirect(id: UUID, handlePosition: HandlePosition, deltaX: Double, deltaY: Double) {
        guard let idx = canvas.elementWrappers.firstIndex(where: { $0.element.id == id }) else { return }
        let el = canvas.elementWrappers[idx].element
        if handlePosition.affectsLeft {
            el.frame.x += deltaX
            el.frame.width = max(0.02, el.frame.width - deltaX)
        }
        if handlePosition.affectsRight  { el.frame.width  = max(0.02, el.frame.width  + deltaX) }
        if handlePosition.affectsTop {
            el.frame.y += deltaY
            el.frame.height = max(0.02, el.frame.height - deltaY)
        }
        if handlePosition.affectsBottom { el.frame.height = max(0.02, el.frame.height + deltaY) }
    }

    func loadTemplate(_ template: Template, templateDir: URL?) {
        recordUndo("导入模板")
        templateDirectory = templateDir
        if let first = template.canvases.first {
            canvas = first
        }
        selectedElementID = nil
        notifyCanvasChanged()
    }

    func loadCanvas(_ c: Canvas) {
        recordUndo("切换画布")
        canvas = c
        selectedElementID = nil
        notifyCanvasChanged()
    }

    func exportTemplate(to url: URL) throws {
        var tmpl = Template(name: "导出模板", sizes: [canvas.storeSize])
        tmpl.canvases = [canvas]
        try tmpl.save(to: url)
    }

    // MARK: - Undo

    private func recordUndo(_ name: String) {
        let snapCanvas = canvases[activeIndex]
        let snapIndex = activeIndex
        let snapSel = selectedElementID
        undoManager.registerUndo(withTarget: self) { target in
            target.canvases[snapIndex] = snapCanvas
            target.notifyCanvasChanged()
            target.selectedElementID = snapSel
        }
        undoManager.setActionName(name)
    }

    private func recordUndoForList(_ name: String) {
        let snapCanvases = canvases
        let snapIndex = activeIndex
        let snapSel = selectedElementID
        undoManager.registerUndo(withTarget: self) { target in
            target.canvases = snapCanvases
            target.activeIndex = snapIndex
            target.selectedElementID = snapSel
            target.notifyCanvasListChanged()
            target.notifyCanvasChanged()
        }
        undoManager.setActionName(name)
    }
}
