import Foundation
import CoreGraphics

// MARK: - Platform & Device Type

enum Platform: String, Codable, CaseIterable {
    case apple = "apple"
    case android = "android"
}

enum DeviceType: String, Codable {
    case phone
    case tablet
    case mac
    case graphic  // feature graphic / banner
}

// MARK: - StoreSize

enum StoreSize: String, CaseIterable, Codable {
    // Apple App Store
    case iphone67      // iPhone 15 Pro Max, 14 Plus: 1290×2796
    case iphone65      // iPhone 11 Pro Max, XS Max: 1242×2688
    case iphone55      // iPhone 8 Plus, 7 Plus: 1242×2208
    case ipadPro129    // iPad Pro 12.9": 2048×2732
    case macRetina     // Mac (Retina): 2560×1600
    // Google Play Store
    case androidPhone       // Phone: 1080×1920
    case androidTablet7     // 7" Tablet: 1200×1920
    case androidTablet10    // 10" Tablet: 1920×1200
    case featureGraphic     // Feature Graphic: 1024×500

    var pixelSize: CGSize {
        switch self {
        case .iphone67:         return CGSize(width: 1290, height: 2796)
        case .iphone65:         return CGSize(width: 1242, height: 2688)
        case .iphone55:         return CGSize(width: 1242, height: 2208)
        case .ipadPro129:       return CGSize(width: 2048, height: 2732)
        case .macRetina:        return CGSize(width: 2560, height: 1600)
        case .androidPhone:     return CGSize(width: 1080, height: 1920)
        case .androidTablet7:   return CGSize(width: 1200, height: 1920)
        case .androidTablet10:  return CGSize(width: 1920, height: 1200)
        case .featureGraphic:   return CGSize(width: 1024, height: 500)
        }
    }

    var displayName: String {
        switch self {
        case .iphone67:         return "iPhone 6.7\" (1290×2796)"
        case .iphone65:         return "iPhone 6.5\" (1242×2688)"
        case .iphone55:         return "iPhone 5.5\" (1242×2208)"
        case .ipadPro129:       return "iPad Pro 12.9\" (2048×2732)"
        case .macRetina:        return "Mac Retina (2560×1600)"
        case .androidPhone:     return "Android 手机 (1080×1920)"
        case .androidTablet7:   return "Android 7\" 平板 (1200×1920)"
        case .androidTablet10:  return "Android 10\" 平板 (1920×1200)"
        case .featureGraphic:   return "Feature Graphic (1024×500)"
        }
    }

    var platform: Platform {
        switch self {
        case .iphone67, .iphone65, .iphone55, .ipadPro129, .macRetina:
            return .apple
        case .androidPhone, .androidTablet7, .androidTablet10, .featureGraphic:
            return .android
        }
    }

    var deviceType: DeviceType {
        switch self {
        case .iphone67, .iphone65, .iphone55, .androidPhone:
            return .phone
        case .ipadPro129, .androidTablet7, .androidTablet10:
            return .tablet
        case .macRetina:
            return .mac
        case .featureGraphic:
            return .graphic
        }
    }

    var aspectRatio: CGFloat {
        pixelSize.width / pixelSize.height
    }

    static var appleGroup: [StoreSize] {
        [.iphone67, .iphone65, .iphone55, .ipadPro129, .macRetina]
    }

    static var androidGroup: [StoreSize] {
        [.androidPhone, .androidTablet7, .androidTablet10, .featureGraphic]
    }
}
