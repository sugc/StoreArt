import Foundation
import AppKit

// MARK: - BackgroundConfig

enum BackgroundType: String, Codable {
    case solidColor, gradient, image
}

struct GradientStop: Codable {
    var colorHex: String
    var location: Double  // 0.0~1.0
}

struct BackgroundConfig: Codable {
    var type: BackgroundType
    // solid color
    var colorHex: String
    // gradient
    var gradientStops: [GradientStop]
    var gradientAngle: Double    // degrees, 0 = left→right, 90 = bottom→top
    // image
    var imagePath: String       // relative or absolute path
    var imageContentMode: ImageElement.ImageContentMode

    init() {
        type = .solidColor
        colorHex = "#1A73E8"
        gradientStops = [
            GradientStop(colorHex: "#1A73E8", location: 0),
            GradientStop(colorHex: "#0D47A1", location: 1)
        ]
        gradientAngle = 135
        imagePath = ""
        imageContentMode = .fill
    }

    static func solid(_ hex: String) -> BackgroundConfig {
        var c = BackgroundConfig()
        c.type = .solidColor
        c.colorHex = hex
        return c
    }

    static func gradient(colors: [String], angle: Double = 135) -> BackgroundConfig {
        var c = BackgroundConfig()
        c.type = .gradient
        c.gradientStops = colors.enumerated().map { i, hex in
            GradientStop(colorHex: hex, location: Double(i) / Double(max(colors.count - 1, 1)))
        }
        c.gradientAngle = angle
        return c
    }

    static func image(_ path: String, contentMode: ImageElement.ImageContentMode = .fill) -> BackgroundConfig {
        var c = BackgroundConfig()
        c.type = .image
        c.imagePath = path
        c.imageContentMode = contentMode
        return c
    }
}

// MARK: - Canvas

struct Canvas: Codable {
    var id: UUID
    var storeSize: StoreSizeConfig
    var background: BackgroundConfig
    var elementWrappers: [CanvasElementWrapper]

    var elements: [CanvasElement] {
        get { elementWrappers.map(\.element) }
        set { elementWrappers = newValue.map { CanvasElementWrapper($0) } }
    }

    init(storeSize: StoreSizeConfig = ConfigStore.shared.defaultSize) {
        id = UUID()
        self.storeSize = storeSize
        background = BackgroundConfig()
        elementWrappers = []
    }

    // Encode storeSize as its name string for compact JSON.
    private enum CodingKeys: String, CodingKey {
        case id, storeSize, background, elementWrappers = "elements"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        let sizeName = try c.decode(String.self, forKey: .storeSize)
        storeSize = ConfigStore.shared.size(named: sizeName) ?? ConfigStore.shared.defaultSize
        background = try c.decode(BackgroundConfig.self, forKey: .background)
        elementWrappers = try c.decode([CanvasElementWrapper].self, forKey: .elementWrappers)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id,              forKey: .id)
        try c.encode(storeSize.name,  forKey: .storeSize)
        try c.encode(background,      forKey: .background)
        try c.encode(elementWrappers, forKey: .elementWrappers)
    }
}

// MARK: - Canvas element helpers

extension Canvas {
    mutating func addElement(_ element: CanvasElement) {
        element.zIndex = (elementWrappers.map { $0.element.zIndex }.max() ?? -1) + 1
        elementWrappers.append(CanvasElementWrapper(element))
    }

    mutating func removeElement(id: UUID) {
        elementWrappers.removeAll { $0.element.id == id }
    }

    mutating func moveElement(id: UUID, toZIndex zIndex: Int) {
        guard let idx = elementWrappers.firstIndex(where: { $0.element.id == id }) else { return }
        elementWrappers[idx].element.zIndex = zIndex
        elementWrappers.sort { $0.element.zIndex < $1.element.zIndex }
    }

    var sortedElements: [CanvasElement] {
        elements.sorted { $0.zIndex < $1.zIndex }
    }
}
