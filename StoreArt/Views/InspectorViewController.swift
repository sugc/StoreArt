import AppKit

// MARK: - InspectorViewController
// Right panel: shows properties of the selected element (or canvas background when nothing selected).

class InspectorViewController: NSViewController {

    private let canvasController: CanvasController
    private var scrollView: NSScrollView!
    private var contentStack: NSStackView!
    private var currentPanelVC: NSViewController?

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

        scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        contentStack = NSStackView()
        contentStack.orientation = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 0
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = contentStack
        NSLayoutConstraint.activate([
            contentStack.widthAnchor.constraint(equalTo: scrollView.widthAnchor)
        ])

        canvasController.addSelectionObserver(self) { [weak self] _ in
            self?.refreshPanel()
        }
        canvasController.addCanvasObserver(self) { [weak self] in
            self?.refreshPanel()
        }
        canvasController.addCanvasListObserver(self) { [weak self] in
            self?.refreshPanel()
        }
        refreshPanel()
    }

    private func refreshPanel() {
        currentPanelVC?.view.removeFromSuperview()
        currentPanelVC?.removeFromParent()
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let selectedID = canvasController.selectedElementID
        if let id = selectedID,
           let el = canvasController.canvas.elements.first(where: { $0.id == id }) {
            let panelVC = makePanel(for: el)
            addChild(panelVC)
            contentStack.addArrangedSubview(panelVC.view)
            currentPanelVC = panelVC
        } else {
            let panelVC = CanvasBackgroundPanelVC(canvasController: canvasController)
            addChild(panelVC)
            contentStack.addArrangedSubview(panelVC.view)
            currentPanelVC = panelVC
        }
    }

    private func makePanel(for element: CanvasElement) -> NSViewController {
        switch element.type {
        case .text:
            return TextInspectorVC(canvasController: canvasController, element: element as! TextElement)
        case .image:
            return ImageInspectorVC(canvasController: canvasController, element: element as! ImageElement)
        case .deviceFrame:
            return DeviceFrameInspectorVC(canvasController: canvasController, element: element as! DeviceFrameElement)
        }
    }
}

// MARK: - InspectorPanelBase (shared layout helpers)

class InspectorPanelBase: NSViewController {

    let canvasController: CanvasController

    init(canvasController: CanvasController) {
        self.canvasController = canvasController
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        view = NSView()
        view.wantsLayer = true
    }

    func makeStack() -> NSStackView {
        let s = NSStackView()
        s.orientation = .vertical
        s.alignment = .leading
        s.spacing = 8
        s.edgeInsets = NSEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        s.translatesAutoresizingMaskIntoConstraints = false
        return s
    }

    func sectionHeader(_ title: String) -> NSTextField {
        let tf = NSTextField(labelWithString: title.uppercased())
        tf.font = NSFont.boldSystemFont(ofSize: 10)
        tf.textColor = .secondaryLabelColor
        return tf
    }

    func labeledRow(_ label: String, control: NSView) -> NSStackView {
        let lbl = NSTextField(labelWithString: label)
        lbl.font = NSFont.systemFont(ofSize: 12)
        lbl.textColor = .labelColor
        lbl.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        lbl.widthAnchor.constraint(equalToConstant: 70).isActive = true

        let row = NSStackView(views: [lbl, control])
        row.orientation = .horizontal
        row.spacing = 8
        row.alignment = .centerY
        return row
    }

    func separator() -> NSView {
        let v = NSView()
        v.wantsLayer = true
        v.layer?.backgroundColor = NSColor.separatorColor.cgColor
        v.heightAnchor.constraint(equalToConstant: 1).isActive = true
        return v
    }
}

// MARK: - CanvasBackgroundPanelVC

class CanvasBackgroundPanelVC: InspectorPanelBase {

    override func viewDidLoad() {
        super.viewDidLoad()

        let stack = makeStack()
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: view.topAnchor)
        ])

        stack.addArrangedSubview(sectionHeader("画布背景"))
        stack.addArrangedSubview(separator())

        let bg = canvasController.canvas.background
        let typeSeg = NSSegmentedControl(labels: ["纯色", "渐变", "图片"], trackingMode: .selectOne, target: self, action: #selector(bgTypeChanged(_:)))
        typeSeg.selectedSegment = ["solidColor": 0, "gradient": 1, "image": 2][bg.type.rawValue] ?? 0
        stack.addArrangedSubview(labeledRow("类型", control: typeSeg))

        // Color well (solid)
        let colorWell = NSColorWell()
        colorWell.color = NSColor(hexString: bg.colorHex) ?? .blue
        colorWell.target = self
        colorWell.action = #selector(bgColorChanged(_:))
        colorWell.widthAnchor.constraint(equalToConstant: 44).isActive = true
        colorWell.heightAnchor.constraint(equalToConstant: 28).isActive = true
        stack.addArrangedSubview(labeledRow("颜色", control: colorWell))

        stack.addArrangedSubview(sectionHeader("画布尺寸"))
        stack.addArrangedSubview(separator())

        let sizes = ConfigStore.shared.sizes
        let sizePopup = NSPopUpButton()
        for size in sizes { sizePopup.addItem(withTitle: size.displayName) }
        if let idx = sizes.firstIndex(of: canvasController.canvas.storeSize) {
            sizePopup.selectItem(at: idx)
        }
        sizePopup.target = self
        sizePopup.action = #selector(sizeChanged(_:))
        stack.addArrangedSubview(labeledRow("尺寸", control: sizePopup))
    }

    @objc private func sizeChanged(_ sender: NSPopUpButton) {
        let sizes = ConfigStore.shared.sizes
        guard sender.indexOfSelectedItem < sizes.count else { return }
        canvasController.setSize(sizes[sender.indexOfSelectedItem])
    }

    @objc private func bgTypeChanged(_ sender: NSSegmentedControl) {
        let types: [BackgroundType] = [.solidColor, .gradient, .image]
        var bg = canvasController.canvas.background
        bg.type = types[sender.selectedSegment]
        canvasController.setBackground(bg)
    }

    @objc private func bgColorChanged(_ sender: NSColorWell) {
        var bg = canvasController.canvas.background
        bg.colorHex = sender.color.hexString
        canvasController.setBackground(bg)
    }
}

// MARK: - TextInspectorVC

class TextInspectorVC: InspectorPanelBase {

    private let element: TextElement

    init(canvasController: CanvasController, element: TextElement) {
        self.element = element
        super.init(canvasController: canvasController)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        let stack = makeStack()
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: view.topAnchor)
        ])

        stack.addArrangedSubview(sectionHeader("文字"))
        stack.addArrangedSubview(separator())

        // Text content
        let textField = NSTextField(string: element.text)
        textField.font = NSFont.systemFont(ofSize: 12)
        textField.target = self
        textField.action = #selector(textChanged(_:))
        textField.widthAnchor.constraint(equalToConstant: 140).isActive = true
        stack.addArrangedSubview(labeledRow("内容", control: textField))

        // Color
        let colorWell = NSColorWell()
        colorWell.color = element.resolvedColor()
        colorWell.target = self
        colorWell.action = #selector(colorChanged(_:))
        colorWell.widthAnchor.constraint(equalToConstant: 44).isActive = true
        colorWell.heightAnchor.constraint(equalToConstant: 28).isActive = true
        stack.addArrangedSubview(labeledRow("颜色", control: colorWell))

        // Font size
        let sizeField = NSTextField(string: String(format: "%.2f", element.fontSize))
        sizeField.target = self
        sizeField.action = #selector(fontSizeChanged(_:))
        sizeField.widthAnchor.constraint(equalToConstant: 60).isActive = true
        stack.addArrangedSubview(labeledRow("字号(%)", control: sizeField))

        // Alignment
        let alignSeg = NSSegmentedControl(images: [
            NSImage(systemSymbolName: "text.alignleft", accessibilityDescription: nil)!,
            NSImage(systemSymbolName: "text.aligncenter", accessibilityDescription: nil)!,
            NSImage(systemSymbolName: "text.alignright", accessibilityDescription: nil)!
        ], trackingMode: .selectOne, target: self, action: #selector(alignmentChanged(_:)))
        alignSeg.selectedSegment = ["left": 0, "center": 1, "right": 2][element.alignment.rawValue] ?? 1
        stack.addArrangedSubview(labeledRow("对齐", control: alignSeg))

        // Bold / Italic
        let boldCheck = NSButton(checkboxWithTitle: "粗体", target: self, action: #selector(boldChanged(_:)))
        boldCheck.state = element.bold ? .on : .off
        let italicCheck = NSButton(checkboxWithTitle: "斜体", target: self, action: #selector(italicChanged(_:)))
        italicCheck.state = element.italic ? .on : .off
        let row = NSStackView(views: [boldCheck, italicCheck])
        row.spacing = 12
        stack.addArrangedSubview(row)

        addCommonFields(to: stack, element: element)
    }

    @objc private func textChanged(_ sender: NSTextField) {
        canvasController.updateElement(id: element.id) { ($0 as? TextElement)?.text = sender.stringValue }
    }
    @objc private func colorChanged(_ sender: NSColorWell) {
        canvasController.updateElement(id: element.id) { ($0 as? TextElement)?.colorHex = sender.color.hexString }
    }
    @objc private func fontSizeChanged(_ sender: NSTextField) {
        let v = Double(sender.stringValue) ?? element.fontSize
        canvasController.updateElement(id: element.id) { ($0 as? TextElement)?.fontSize = v }
    }
    @objc private func alignmentChanged(_ sender: NSSegmentedControl) {
        let aligns: [TextAlignment] = [.left, .center, .right]
        canvasController.updateElement(id: element.id) { ($0 as? TextElement)?.alignment = aligns[sender.selectedSegment] }
    }
    @objc private func boldChanged(_ sender: NSButton) {
        canvasController.updateElement(id: element.id) { ($0 as? TextElement)?.bold = sender.state == .on }
    }
    @objc private func italicChanged(_ sender: NSButton) {
        canvasController.updateElement(id: element.id) { ($0 as? TextElement)?.italic = sender.state == .on }
    }
}

// MARK: - ImageInspectorVC

class ImageInspectorVC: InspectorPanelBase {

    private let element: ImageElement

    init(canvasController: CanvasController, element: ImageElement) {
        self.element = element
        super.init(canvasController: canvasController)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        let stack = makeStack()
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: view.topAnchor)
        ])

        stack.addArrangedSubview(sectionHeader("图片"))
        stack.addArrangedSubview(separator())

        let chooseBtn = NSButton(title: "选择图片...", target: self, action: #selector(choosePicture))
        stack.addArrangedSubview(chooseBtn)

        let pathLbl = NSTextField(labelWithString: (element.imagePath as NSString).lastPathComponent)
        pathLbl.font = NSFont.systemFont(ofSize: 11)
        pathLbl.textColor = .secondaryLabelColor
        pathLbl.lineBreakMode = .byTruncatingMiddle
        stack.addArrangedSubview(pathLbl)

        // Content mode
        let modePopup = NSPopUpButton()
        modePopup.addItem(withTitle: "填充 (Fill)")
        modePopup.addItem(withTitle: "适合 (Fit)")
        modePopup.addItem(withTitle: "拉伸 (Stretch)")
        modePopup.selectItem(at: ["fill": 0, "fit": 1, "stretch": 2][element.contentMode.rawValue] ?? 0)
        modePopup.target = self
        modePopup.action = #selector(contentModeChanged(_:))
        stack.addArrangedSubview(labeledRow("模式", control: modePopup))

        addCommonFields(to: stack, element: element)
    }

    @objc private func choosePicture() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.begin { [weak self] r in
            guard r == .OK, let url = panel.url, let self = self else { return }
            self.canvasController.updateElement(id: self.element.id) { ($0 as? ImageElement)?.imagePath = url.path }
        }
    }

    @objc private func contentModeChanged(_ sender: NSPopUpButton) {
        let modes: [ImageElement.ImageContentMode] = [.fill, .fit, .stretch]
        canvasController.updateElement(id: element.id) { ($0 as? ImageElement)?.contentMode = modes[sender.indexOfSelectedItem] }
    }
}

// MARK: - DeviceFrameInspectorVC

class DeviceFrameInspectorVC: InspectorPanelBase {

    private let element: DeviceFrameElement

    init(canvasController: CanvasController, element: DeviceFrameElement) {
        self.element = element
        super.init(canvasController: canvasController)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        let stack = makeStack()
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: view.topAnchor)
        ])

        stack.addArrangedSubview(sectionHeader("设备边框"))
        stack.addArrangedSubview(separator())

        // Device model popup (from ConfigStore)
        let allEntries = ConfigStore.shared.allDeviceEntries
        let modelPopup = NSPopUpButton()
        for entry in allEntries { modelPopup.addItem(withTitle: entry.title) }
        if let idx = allEntries.firstIndex(where: { $0.modelName == element.modelName }) {
            modelPopup.selectItem(at: idx)
        }
        modelPopup.target = self
        modelPopup.action = #selector(modelChanged(_:))
        stack.addArrangedSubview(labeledRow("设备", control: modelPopup))

        stack.addArrangedSubview(sectionHeader("3D 旋转"))
        stack.addArrangedSubview(separator())

        let tiltSlider = NSSlider(value: element.tiltAngle, minValue: -180, maxValue: 180, target: self, action: #selector(tiltChanged(_:)))
        stack.addArrangedSubview(labeledRow("偏转 Y°", control: tiltSlider))

        let elevSlider = NSSlider(value: element.elevationAngle, minValue: -180, maxValue: 180, target: self, action: #selector(elevationChanged(_:)))
        stack.addArrangedSubview(labeledRow("俯仰 X°", control: elevSlider))

        let rollSlider = NSSlider(value: element.rollAngle, minValue: -180, maxValue: 180, target: self, action: #selector(rollChanged(_:)))
        stack.addArrangedSubview(labeledRow("翻滚 Z°", control: rollSlider))

        // Screen image
        let screenBtn = NSButton(title: element.screenImagePath != nil ? "更换截图..." : "设置截图...", target: self, action: #selector(chooseScreenImage))
        stack.addArrangedSubview(screenBtn)

        // Options
        let reflCheck = NSButton(checkboxWithTitle: "反光效果", target: self, action: #selector(reflectionChanged(_:)))
        reflCheck.state = element.showReflection ? .on : .off
        stack.addArrangedSubview(reflCheck)

        let shadowCheck = NSButton(checkboxWithTitle: "阴影", target: self, action: #selector(shadowChanged(_:)))
        shadowCheck.state = element.showShadow ? .on : .off
        stack.addArrangedSubview(shadowCheck)

        addCommonFields(to: stack, element: element)
    }

    @objc private func modelChanged(_ sender: NSPopUpButton) {
        let entries = ConfigStore.shared.allDeviceEntries
        guard sender.indexOfSelectedItem < entries.count else { return }
        let modelName = entries[sender.indexOfSelectedItem].modelName
        canvasController.updateElement(id: element.id) { ($0 as? DeviceFrameElement)?.modelName = modelName }
    }
    @objc private func tiltChanged(_ sender: NSSlider) {
        canvasController.updateElement(id: element.id) { ($0 as? DeviceFrameElement)?.tiltAngle = sender.doubleValue }
    }
    @objc private func elevationChanged(_ sender: NSSlider) {
        canvasController.updateElement(id: element.id) { ($0 as? DeviceFrameElement)?.elevationAngle = sender.doubleValue }
    }
    @objc private func rollChanged(_ sender: NSSlider) {
        canvasController.updateElement(id: element.id) { ($0 as? DeviceFrameElement)?.rollAngle = sender.doubleValue }
    }
    @objc private func reflectionChanged(_ sender: NSButton) {
        canvasController.updateElement(id: element.id) { ($0 as? DeviceFrameElement)?.showReflection = sender.state == .on }
    }
    @objc private func shadowChanged(_ sender: NSButton) {
        canvasController.updateElement(id: element.id) { ($0 as? DeviceFrameElement)?.showShadow = sender.state == .on }
    }
    @objc private func chooseScreenImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.begin { [weak self] r in
            guard r == .OK, let url = panel.url, let self = self else { return }
            self.canvasController.updateElement(id: self.element.id) {
                ($0 as? DeviceFrameElement)?.screenImagePath = url.path
            }
        }
    }
}

// MARK: - Common inspector fields (position, size, opacity, rotation)

extension InspectorPanelBase {

    func addCommonFields(to stack: NSStackView, element: CanvasElement) {
        stack.addArrangedSubview(separator())
        stack.addArrangedSubview(sectionHeader("变换"))

        let f = element.frame
        func numField(_ val: Double) -> NSTextField {
            let tf = NSTextField(string: String(format: "%.3f", val))
            tf.widthAnchor.constraint(equalToConstant: 60).isActive = true
            return tf
        }

        let xField = numField(f.x);  xField.tag = 100
        let yField = numField(f.y);  yField.tag = 101
        let wField = numField(f.width);  wField.tag = 102
        let hField = numField(f.height); hField.tag = 103
        let rField = numField(element.rotation); rField.tag = 104
        let oSlider = NSSlider(value: element.opacity, minValue: 0, maxValue: 1, target: self, action: #selector(opacityChanged(_:)))
        oSlider.tag = element.id.hashValue

        for field in [xField, yField, wField, hField, rField] {
            field.target = self; field.action = #selector(frameFieldChanged(_:))
        }

        let posRow = NSStackView(views: [
            NSTextField(labelWithString: "X"), xField,
            NSTextField(labelWithString: "Y"), yField
        ])
        posRow.spacing = 4
        stack.addArrangedSubview(posRow)

        let sizeRow = NSStackView(views: [
            NSTextField(labelWithString: "W"), wField,
            NSTextField(labelWithString: "H"), hField
        ])
        sizeRow.spacing = 4
        stack.addArrangedSubview(sizeRow)

        stack.addArrangedSubview(labeledRow("旋转°", control: rField))
        stack.addArrangedSubview(labeledRow("透明度", control: oSlider))
    }

    @objc private func frameFieldChanged(_ sender: NSTextField) {
        guard let id = canvasController.selectedElementID else { return }
        let v = Double(sender.stringValue) ?? 0
        switch sender.tag {
        case 100: canvasController.updateElement(id: id) { $0.frame.x = v }
        case 101: canvasController.updateElement(id: id) { $0.frame.y = v }
        case 102: canvasController.updateElement(id: id) { $0.frame.width = max(0.01, v) }
        case 103: canvasController.updateElement(id: id) { $0.frame.height = max(0.01, v) }
        case 104: canvasController.updateElement(id: id) { $0.rotation = v }
        default: break
        }
    }

    @objc private func opacityChanged(_ sender: NSSlider) {
        guard let id = canvasController.selectedElementID else { return }
        canvasController.updateElement(id: id) { $0.opacity = sender.doubleValue }
    }
}
