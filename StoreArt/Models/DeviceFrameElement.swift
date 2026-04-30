import Foundation
import CoreGraphics

// MARK: - DeviceModel

enum DeviceModel: String, CaseIterable, Codable {
    // Apple iPhone
    case iphone15ProMax     // Dynamic Island, 6.7"
    case iphone15           // Dynamic Island, 6.1"
    case iphone14ProMax     // Dynamic Island, 6.7"
    case iphone8Plus        // Home button, Touch ID, 5.5"
    // Apple iPad
    case iPadPro129         // No Home button, 12.9"
    case iPadPro11          // No Home button, 11"
    // Mac
    case macbookPro16       // Notch display, 16"
    case macDesktop         // Generic desktop monitor frame
    // Android
    case pixel8Pro          // Punch-hole, 6.7"
    case pixel8             // Punch-hole, 6.2"
    case samsungS24Ultra    // Punch-hole, 6.8"
    case androidPhoneGeneric  // Generic Android phone
    case androidTabletGeneric // Generic 10" tablet

    var displayName: String {
        switch self {
        case .iphone15ProMax:      return "iPhone 15 Pro Max"
        case .iphone15:            return "iPhone 15"
        case .iphone14ProMax:      return "iPhone 14 Pro Max"
        case .iphone8Plus:         return "iPhone 8 Plus"
        case .iPadPro129:          return "iPad Pro 12.9\""
        case .iPadPro11:           return "iPad Pro 11\""
        case .macbookPro16:        return "MacBook Pro 16\""
        case .macDesktop:          return "Mac Desktop"
        case .pixel8Pro:           return "Pixel 8 Pro"
        case .pixel8:              return "Pixel 8"
        case .samsungS24Ultra:     return "Samsung S24 Ultra"
        case .androidPhoneGeneric: return "Android 手机（通用）"
        case .androidTabletGeneric:return "Android 平板（通用）"
        }
    }

    var isPortrait: Bool {
        switch self {
        case .macDesktop, .macbookPro16: return false
        case .androidTabletGeneric:      return false
        default:                          return true
        }
    }

    var platform: Platform {
        switch self {
        case .pixel8Pro, .pixel8, .samsungS24Ultra,
             .androidPhoneGeneric, .androidTabletGeneric:
            return .android
        default:
            return .apple
        }
    }
}

// MARK: - Frame Style & Color

enum FrameStyle: String, Codable {
    case flat2D        = "flat2D"
    case perspective3D = "perspective3D"
}

enum FrameColor: String, CaseIterable, Codable {
    case black, silver, gold, titanium, deepPurple, spaceGray

    var displayName: String {
        switch self {
        case .black:       return "黑色"
        case .silver:      return "银色"
        case .gold:        return "金色"
        case .titanium:    return "钛金属"
        case .deepPurple:  return "深紫色"
        case .spaceGray:   return "深空灰"
        }
    }
}

// MARK: - DeviceGeometry (normalized proportions)

struct DeviceGeometry {
    var cornerRadius: CGFloat       // as fraction of device width
    var bezelInset: CGFloat         // top bezel fraction of device height
    var bottomBezel: CGFloat        // bottom bezel fraction
    var sideBezel: CGFloat          // side bezel fraction of device width
    var notchStyle: NotchStyle
    var hasHomeButton: Bool
    var buttonLayout: ButtonLayout

    enum NotchStyle {
        case none
        case notch(widthFraction: CGFloat, heightFraction: CGFloat)
        case dynamicIsland(widthFraction: CGFloat, heightFraction: CGFloat)
        case punchHole(fraction: CGFloat)
    }

    enum ButtonLayout {
        case none
        case iphone       // volume left, power right
        case ipad         // volume right, power top
        case mac          // none
        case android      // volume right, power right
    }
}

// MARK: - DeviceFrameElement

class DeviceFrameElement: CanvasElement {
    var frameStyle: FrameStyle
    var deviceModel: DeviceModel
    var frameColor: FrameColor
    var screenImagePath: String?   // relative path to app screenshot
    var tiltAngle: Double          // horizontal tilt, 0~45° (3D only)
    var elevationAngle: Double     // vertical elevation, 0~30° (3D only)
    var showReflection: Bool       // whether to draw glossy reflection (2D)
    var showShadow: Bool           // drop shadow (2D & 3D)

    init(deviceModel: DeviceModel = .iphone15ProMax) {
        frameStyle = .flat2D
        self.deviceModel = deviceModel
        frameColor = .black
        screenImagePath = nil
        tiltAngle = 12.0
        elevationAngle = 8.0
        showReflection = true
        showShadow = true
        super.init(type: .deviceFrame)
        frame = NormalizedRect(x: 0.1, y: 0.1, width: 0.8, height: 0.75)
    }

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case frameStyle, deviceModel, frameColor, screenImagePath
        case tiltAngle, elevationAngle, showReflection, showShadow
    }

    required init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        frameStyle        = try container.decodeIfPresent(FrameStyle.self, forKey: .frameStyle) ?? .flat2D
        deviceModel       = try container.decodeIfPresent(DeviceModel.self, forKey: .deviceModel) ?? .iphone15ProMax
        frameColor        = try container.decodeIfPresent(FrameColor.self, forKey: .frameColor) ?? .black
        screenImagePath   = try container.decodeIfPresent(String.self, forKey: .screenImagePath)
        tiltAngle         = try container.decodeIfPresent(Double.self, forKey: .tiltAngle) ?? 12.0
        elevationAngle    = try container.decodeIfPresent(Double.self, forKey: .elevationAngle) ?? 8.0
        showReflection    = try container.decodeIfPresent(Bool.self, forKey: .showReflection) ?? true
        showShadow        = try container.decodeIfPresent(Bool.self, forKey: .showShadow) ?? true
        try super.init(from: decoder)
    }

    override func encode(to encoder: Encoder) throws {
        try super.encode(to: encoder)
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(frameStyle, forKey: .frameStyle)
        try container.encode(deviceModel, forKey: .deviceModel)
        try container.encode(frameColor, forKey: .frameColor)
        try container.encodeIfPresent(screenImagePath, forKey: .screenImagePath)
        try container.encode(tiltAngle, forKey: .tiltAngle)
        try container.encode(elevationAngle, forKey: .elevationAngle)
        try container.encode(showReflection, forKey: .showReflection)
        try container.encode(showShadow, forKey: .showShadow)
    }
}

// MARK: - DeviceGeometry presets

extension DeviceModel {
    var geometry: DeviceGeometry {
        switch self {
        case .iphone15ProMax, .iphone15, .iphone14ProMax:
            return DeviceGeometry(
                cornerRadius: 0.12,
                bezelInset: 0.04,
                bottomBezel: 0.04,
                sideBezel: 0.04,
                notchStyle: .dynamicIsland(widthFraction: 0.30, heightFraction: 0.035),
                hasHomeButton: false,
                buttonLayout: .iphone
            )
        case .iphone8Plus:
            return DeviceGeometry(
                cornerRadius: 0.10,
                bezelInset: 0.12,
                bottomBezel: 0.15,
                sideBezel: 0.04,
                notchStyle: .none,
                hasHomeButton: true,
                buttonLayout: .iphone
            )
        case .iPadPro129, .iPadPro11:
            return DeviceGeometry(
                cornerRadius: 0.04,
                bezelInset: 0.04,
                bottomBezel: 0.04,
                sideBezel: 0.04,
                notchStyle: .punchHole(fraction: 0.04),
                hasHomeButton: false,
                buttonLayout: .ipad
            )
        case .macbookPro16:
            return DeviceGeometry(
                cornerRadius: 0.03,
                bezelInset: 0.04,
                bottomBezel: 0.06,
                sideBezel: 0.025,
                notchStyle: .notch(widthFraction: 0.22, heightFraction: 0.06),
                hasHomeButton: false,
                buttonLayout: .mac
            )
        case .macDesktop:
            return DeviceGeometry(
                cornerRadius: 0.02,
                bezelInset: 0.04,
                bottomBezel: 0.04,
                sideBezel: 0.04,
                notchStyle: .none,
                hasHomeButton: false,
                buttonLayout: .none
            )
        case .pixel8Pro, .pixel8, .samsungS24Ultra:
            return DeviceGeometry(
                cornerRadius: 0.11,
                bezelInset: 0.03,
                bottomBezel: 0.03,
                sideBezel: 0.04,
                notchStyle: .punchHole(fraction: 0.05),
                hasHomeButton: false,
                buttonLayout: .android
            )
        case .androidPhoneGeneric:
            return DeviceGeometry(
                cornerRadius: 0.08,
                bezelInset: 0.04,
                bottomBezel: 0.05,
                sideBezel: 0.04,
                notchStyle: .punchHole(fraction: 0.05),
                hasHomeButton: false,
                buttonLayout: .android
            )
        case .androidTabletGeneric:
            return DeviceGeometry(
                cornerRadius: 0.04,
                bezelInset: 0.04,
                bottomBezel: 0.04,
                sideBezel: 0.03,
                notchStyle: .punchHole(fraction: 0.04),
                hasHomeButton: false,
                buttonLayout: .android
            )
        }
    }

    // Main body color for the given frame color
    func bodyColor(for frameColor: FrameColor) -> (body: CGColor, screen: CGColor, highlight: CGColor) {
        switch frameColor {
        case .black:
            return (
                CGColor(red: 0.08, green: 0.08, blue: 0.08, alpha: 1),
                CGColor(red: 0.05, green: 0.05, blue: 0.05, alpha: 1),
                CGColor(red: 0.20, green: 0.20, blue: 0.20, alpha: 1)
            )
        case .silver:
            return (
                CGColor(red: 0.88, green: 0.88, blue: 0.90, alpha: 1),
                CGColor(red: 0.10, green: 0.10, blue: 0.10, alpha: 1),
                CGColor(red: 1.0,  green: 1.0,  blue: 1.0,  alpha: 0.6)
            )
        case .gold:
            return (
                CGColor(red: 0.91, green: 0.80, blue: 0.62, alpha: 1),
                CGColor(red: 0.10, green: 0.10, blue: 0.10, alpha: 1),
                CGColor(red: 1.0,  green: 0.95, blue: 0.78, alpha: 0.6)
            )
        case .titanium:
            return (
                CGColor(red: 0.55, green: 0.55, blue: 0.52, alpha: 1),
                CGColor(red: 0.08, green: 0.08, blue: 0.08, alpha: 1),
                CGColor(red: 0.75, green: 0.75, blue: 0.72, alpha: 0.5)
            )
        case .deepPurple:
            return (
                CGColor(red: 0.22, green: 0.16, blue: 0.30, alpha: 1),
                CGColor(red: 0.06, green: 0.04, blue: 0.08, alpha: 1),
                CGColor(red: 0.45, green: 0.35, blue: 0.60, alpha: 0.4)
            )
        case .spaceGray:
            return (
                CGColor(red: 0.25, green: 0.25, blue: 0.26, alpha: 1),
                CGColor(red: 0.07, green: 0.07, blue: 0.07, alpha: 1),
                CGColor(red: 0.45, green: 0.45, blue: 0.46, alpha: 0.4)
            )
        }
    }
}
