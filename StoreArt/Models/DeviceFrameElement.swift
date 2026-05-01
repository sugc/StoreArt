import Foundation
import CoreGraphics

// MARK: - DeviceFrameElement

class DeviceFrameElement: CanvasElement {
    var modelName: String           // USDZ filename (without extension), from DeviceModelConfig.json
    var screenImagePath: String?
    var tiltAngle: Double           // Y-axis rotation, -180 ~ 180°
    var elevationAngle: Double      // X-axis rotation, -180 ~ 180°
    var rollAngle: Double           // Z-axis rotation, -180 ~ 180°
    var showReflection: Bool
    var showShadow: Bool

    init(modelName: String = ConfigStore.shared.defaultModelName) {
        self.modelName = modelName
        screenImagePath = nil
        tiltAngle = 12.0
        elevationAngle = -5.0
        rollAngle = 0.0
        showReflection = true
        showShadow = true
        super.init(type: .deviceFrame)
        frame = NormalizedRect(x: 0.1, y: 0.1, width: 0.8, height: 0.75)
    }

    convenience init(copying src: DeviceFrameElement, screenImagePath: String?) {
        self.init(modelName: src.modelName)
        id             = src.id
        frame          = src.frame
        rotation       = src.rotation
        opacity        = src.opacity
        zIndex         = src.zIndex
        tiltAngle      = src.tiltAngle
        elevationAngle = src.elevationAngle
        rollAngle      = src.rollAngle
        showReflection = src.showReflection
        showShadow     = src.showShadow
        self.screenImagePath = screenImagePath
    }

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case modelName, screenImagePath
        case tiltAngle, elevationAngle, rollAngle, showReflection, showShadow
    }

    required init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        modelName      = try c.decodeIfPresent(String.self, forKey: .modelName)        ?? ConfigStore.shared.defaultModelName
        screenImagePath = try c.decodeIfPresent(String.self, forKey: .screenImagePath)
        tiltAngle      = try c.decodeIfPresent(Double.self,  forKey: .tiltAngle)       ?? 12.0
        elevationAngle = try c.decodeIfPresent(Double.self,  forKey: .elevationAngle)  ?? -5.0
        rollAngle      = try c.decodeIfPresent(Double.self,  forKey: .rollAngle)       ?? 0.0
        showReflection = try c.decodeIfPresent(Bool.self,    forKey: .showReflection)  ?? true
        showShadow     = try c.decodeIfPresent(Bool.self,    forKey: .showShadow)      ?? true
        try super.init(from: decoder)
    }

    override func encode(to encoder: Encoder) throws {
        try super.encode(to: encoder)
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(modelName,      forKey: .modelName)
        try c.encodeIfPresent(screenImagePath, forKey: .screenImagePath)
        try c.encode(tiltAngle,      forKey: .tiltAngle)
        try c.encode(elevationAngle, forKey: .elevationAngle)
        try c.encode(rollAngle,      forKey: .rollAngle)
        try c.encode(showReflection, forKey: .showReflection)
        try c.encode(showShadow,     forKey: .showShadow)
    }
}
