import Foundation

// MARK: - Template

struct Template: Codable {
    var id: UUID
    var name: String
    var version: String            // "1.0"
    var targetSizes: [StoreSize]
    var canvases: [Canvas]         // one canvas per target size
    var description: String        // optional description
    var thumbnailPath: String?     // relative path to preview thumbnail

    init(name: String, sizes: [StoreSize] = [.iphone67]) {
        id = UUID()
        self.name = name
        version = "1.0"
        targetSizes = sizes
        canvases = sizes.map { Canvas(storeSize: $0) }
        description = ""
        thumbnailPath = nil
    }

    // Return canvas for a specific size, or nil if not present.
    func canvas(for size: StoreSize) -> Canvas? {
        canvases.first { $0.storeSize == size }
    }

    mutating func setCanvas(_ canvas: Canvas) {
        if let idx = canvases.firstIndex(where: { $0.storeSize == canvas.storeSize }) {
            canvases[idx] = canvas
        } else {
            canvases.append(canvas)
        }
    }
}

// MARK: - Template JSON  (file extension: .storeart)

extension Template {
    static func load(from url: URL) throws -> Template {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(Template.self, from: data)
    }

    func save(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(self)
        try data.write(to: url, options: .atomic)
    }
}

// MARK: - Built-in sample template

extension Template {
    static var sample: Template {
        var tmpl = Template(name: "蓝色科技风", sizes: [.iphone67, .iphone65])
        for i in tmpl.canvases.indices {
            tmpl.canvases[i].background = .gradient(colors: ["#1A73E8", "#0D47A1"], angle: 135)

            let device = DeviceFrameElement(deviceModel: .iphone15ProMax)
            device.frameStyle = .perspective3D
            device.frameColor = .black
            device.frame = NormalizedRect(x: 0.08, y: 0.10, width: 0.84, height: 0.68)
            device.tiltAngle = 12
            device.elevationAngle = 8
            tmpl.canvases[i].addElement(device)

            let title = TextElement()
            title.text = "您的应用标题"
            title.fontName = "PingFangSC-Semibold"
            title.fontSize = 0.040
            title.colorHex = "#FFFFFF"
            title.alignment = .center
            title.frame = NormalizedRect(x: 0.05, y: 0.82, width: 0.90, height: 0.08)
            tmpl.canvases[i].addElement(title)

            let sub = TextElement()
            sub.text = "副标题描述文案"
            sub.fontName = "PingFangSC-Regular"
            sub.fontSize = 0.025
            sub.colorHex = "#FFFFFFCC"
            sub.alignment = .center
            sub.frame = NormalizedRect(x: 0.05, y: 0.90, width: 0.90, height: 0.06)
            tmpl.canvases[i].addElement(sub)
        }
        return tmpl
    }
}
