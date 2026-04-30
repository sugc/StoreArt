import Foundation
import CoreGraphics

// MARK: - Element Type

enum ElementType: String, Codable {
    case text
    case image
    case deviceFrame
}

// MARK: - CanvasElement (base class, polymorphic Codable)

class CanvasElement: Codable {
    var id: UUID
    var frame: NormalizedRect  // normalized 0.0~1.0 relative to canvas
    var rotation: Double       // degrees
    var opacity: Double        // 0.0~1.0
    var zIndex: Int
    var type: ElementType

    init(type: ElementType) {
        self.id = UUID()
        self.frame = NormalizedRect(x: 0.1, y: 0.1, width: 0.8, height: 0.8)
        self.rotation = 0
        self.opacity = 1.0
        self.zIndex = 0
        self.type = type
    }

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case id, frame, rotation, opacity, zIndex, type
    }

    required init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        frame = try container.decode(NormalizedRect.self, forKey: .frame)
        rotation = try container.decodeIfPresent(Double.self, forKey: .rotation) ?? 0
        opacity = try container.decodeIfPresent(Double.self, forKey: .opacity) ?? 1.0
        zIndex = try container.decodeIfPresent(Int.self, forKey: .zIndex) ?? 0
        type = try container.decode(ElementType.self, forKey: .type)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(frame, forKey: .frame)
        try container.encode(rotation, forKey: .rotation)
        try container.encode(opacity, forKey: .opacity)
        try container.encode(zIndex, forKey: .zIndex)
        try container.encode(type, forKey: .type)
    }

    // MARK: - Polymorphic decode

    static func decode(from decoder: Decoder) throws -> CanvasElement {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(ElementType.self, forKey: .type)
        switch type {
        case .text:        return try TextElement(from: decoder)
        case .image:       return try ImageElement(from: decoder)
        case .deviceFrame: return try DeviceFrameElement(from: decoder)
        }
    }
}

// MARK: - NormalizedRect  (0~1 relative coordinate)

struct NormalizedRect: Codable, Equatable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }

    func toCGRect(canvasSize: CGSize) -> CGRect {
        CGRect(
            x: x * canvasSize.width,
            y: y * canvasSize.height,
            width: width * canvasSize.width,
            height: height * canvasSize.height
        )
    }

    static func from(cgRect: CGRect, canvasSize: CGSize) -> NormalizedRect {
        NormalizedRect(
            x: cgRect.origin.x / canvasSize.width,
            y: cgRect.origin.y / canvasSize.height,
            width: cgRect.width / canvasSize.width,
            height: cgRect.height / canvasSize.height
        )
    }
}

// MARK: - CanvasElementWrapper (for heterogeneous array Codable)

struct CanvasElementWrapper: Codable {
    let element: CanvasElement

    init(_ element: CanvasElement) {
        self.element = element
    }

    init(from decoder: Decoder) throws {
        element = try CanvasElement.decode(from: decoder)
    }

    func encode(to encoder: Encoder) throws {
        try element.encode(to: encoder)
    }
}
