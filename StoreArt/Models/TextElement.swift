import Foundation
import AppKit

enum TextAlignment: String, Codable {
    case left, center, right
}

class TextElement: CanvasElement {
    var text: String
    var fontName: String
    var fontSize: Double        // normalized: relative to canvas height (e.g. 0.04 = 4% of height)
    var colorHex: String        // "#RRGGBB" or "#RRGGBBAA"
    var alignment: TextAlignment
    var bold: Bool
    var italic: Bool
    var lineSpacing: Double     // extra line spacing in normalized units

    init() {
        text = "文字内容"
        fontName = "PingFangSC-Regular"
        fontSize = 0.04
        colorHex = "#FFFFFF"
        alignment = .center
        bold = false
        italic = false
        lineSpacing = 0
        super.init(type: .text)
        frame = NormalizedRect(x: 0.05, y: 0.8, width: 0.9, height: 0.12)
    }

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case text, fontName, fontSize, colorHex, alignment, bold, italic, lineSpacing
    }

    required init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        text = try container.decode(String.self, forKey: .text)
        fontName = try container.decodeIfPresent(String.self, forKey: .fontName) ?? "PingFangSC-Regular"
        fontSize = try container.decodeIfPresent(Double.self, forKey: .fontSize) ?? 0.04
        colorHex = try container.decodeIfPresent(String.self, forKey: .colorHex) ?? "#FFFFFF"
        alignment = try container.decodeIfPresent(TextAlignment.self, forKey: .alignment) ?? .center
        bold = try container.decodeIfPresent(Bool.self, forKey: .bold) ?? false
        italic = try container.decodeIfPresent(Bool.self, forKey: .italic) ?? false
        lineSpacing = try container.decodeIfPresent(Double.self, forKey: .lineSpacing) ?? 0
        try super.init(from: decoder)
    }

    override func encode(to encoder: Encoder) throws {
        try super.encode(to: encoder)
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(text, forKey: .text)
        try container.encode(fontName, forKey: .fontName)
        try container.encode(fontSize, forKey: .fontSize)
        try container.encode(colorHex, forKey: .colorHex)
        try container.encode(alignment, forKey: .alignment)
        try container.encode(bold, forKey: .bold)
        try container.encode(italic, forKey: .italic)
        try container.encode(lineSpacing, forKey: .lineSpacing)
    }

    // MARK: - Computed

    func resolvedFont(canvasHeight: CGFloat) -> NSFont {
        let pointSize = fontSize * canvasHeight
        let descriptor = NSFontDescriptor(name: fontName, size: pointSize)
        var traits: NSFontTraitMask = []
        if bold { traits.insert(.boldFontMask) }
        if italic { traits.insert(.italicFontMask) }
        if traits.isEmpty {
            return NSFont(descriptor: descriptor, size: pointSize)
                ?? NSFont.systemFont(ofSize: pointSize)
        }
        return NSFontManager.shared.font(
            withFamily: descriptor.object(forKey: .family) as? String ?? fontName,
            traits: traits,
            weight: 5,
            size: pointSize
        ) ?? NSFont.systemFont(ofSize: pointSize)
    }

    func resolvedColor() -> NSColor {
        NSColor(hexString: colorHex) ?? .white
    }

    var nsTextAlignment: NSTextAlignment {
        switch alignment {
        case .left:   return .left
        case .center: return .center
        case .right:  return .right
        }
    }
}

// MARK: - NSColor hex extension

extension NSColor {
    convenience init?(hexString: String) {
        var hex = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if hex.hasPrefix("#") { hex = String(hex.dropFirst()) }
        var value: UInt64 = 0
        guard Scanner(string: hex).scanHexInt64(&value) else { return nil }
        switch hex.count {
        case 6:
            self.init(
                red: CGFloat((value >> 16) & 0xFF) / 255,
                green: CGFloat((value >> 8) & 0xFF) / 255,
                blue: CGFloat(value & 0xFF) / 255,
                alpha: 1.0
            )
        case 8:
            self.init(
                red: CGFloat((value >> 24) & 0xFF) / 255,
                green: CGFloat((value >> 16) & 0xFF) / 255,
                blue: CGFloat((value >> 8) & 0xFF) / 255,
                alpha: CGFloat(value & 0xFF) / 255
            )
        default:
            return nil
        }
    }

    var hexString: String {
        guard let color = usingColorSpace(.sRGB) else { return "#FFFFFF" }
        let r = Int(color.redComponent * 255)
        let g = Int(color.greenComponent * 255)
        let b = Int(color.blueComponent * 255)
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
