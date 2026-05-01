import Foundation
import CoreGraphics

// StoreSizeConfig and DeviceModelEntry are defined in ConfigStore.swift.
// This file is kept as a placeholder for any future standalone size utilities.

enum Platform: String, Codable, CaseIterable {
    case apple = "apple"
    case android = "android"
}
