import Foundation

// MARK: - Template

struct Template: Codable {
    var id: UUID
    var name: String
    var version: String
    var targetSizes: [String]      // size names (matches StoreSizeConfig.name)
    var canvases: [Canvas]
    var description: String
    var thumbnailPath: String?

    init(name: String, sizes: [StoreSizeConfig] = [ConfigStore.shared.defaultSize]) {
        id = UUID()
        self.name = name
        version = "1.0"
        targetSizes = sizes.map(\.name)
        canvases = sizes.map { Canvas(storeSize: $0) }
        description = ""
        thumbnailPath = nil
    }

    func canvas(for size: StoreSizeConfig) -> Canvas? {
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

// MARK: - Template JSON (file extension: .storeart)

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

// MARK: - Built-in sample template (uses first device from config)

extension Template {
    static var sample: Template {
        let sizes = Array(ConfigStore.shared.sizes.prefix(2))
        var tmpl = Template(name: "蓝色科技风", sizes: sizes)
        let firstModel = ConfigStore.shared.defaultModelName
        for i in tmpl.canvases.indices {
            tmpl.canvases[i].background = .gradient(colors: ["#1A73E8", "#0D47A1"], angle: 135)

            let device = DeviceFrameElement(modelName: firstModel)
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
        }
        return tmpl
    }
}
