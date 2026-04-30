import Foundation
import AppKit

class ImageElement: CanvasElement {
    // Relative path from template directory, or absolute path for in-session images.
    var imagePath: String
    var contentMode: ImageContentMode
    var cornerRadius: Double    // normalized (relative to shorter side)

    enum ImageContentMode: String, Codable {
        case fill         // aspect fill (crops edges)
        case fit          // aspect fit (letterbox)
        case stretch      // stretch to fill
    }

    init() {
        imagePath = ""
        contentMode = .fill
        cornerRadius = 0
        super.init(type: .image)
        frame = NormalizedRect(x: 0.0, y: 0.0, width: 1.0, height: 1.0)
    }

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case imagePath, contentMode, cornerRadius
    }

    required init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        imagePath = try container.decodeIfPresent(String.self, forKey: .imagePath) ?? ""
        contentMode = try container.decodeIfPresent(ImageContentMode.self, forKey: .contentMode) ?? .fill
        cornerRadius = try container.decodeIfPresent(Double.self, forKey: .cornerRadius) ?? 0
        try super.init(from: decoder)
    }

    override func encode(to encoder: Encoder) throws {
        try super.encode(to: encoder)
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(imagePath, forKey: .imagePath)
        try container.encode(contentMode, forKey: .contentMode)
        try container.encode(cornerRadius, forKey: .cornerRadius)
    }

    // Resolve the actual image given the template directory.
    func resolvedImage(templateDir: URL?) -> NSImage? {
        if imagePath.isEmpty { return nil }
        if imagePath.hasPrefix("/") {
            return NSImage(contentsOfFile: imagePath)
        }
        guard let dir = templateDir else { return nil }
        let url = dir.appendingPathComponent(imagePath)
        return NSImage(contentsOf: url)
    }
}
