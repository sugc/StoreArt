import Foundation
import CoreGraphics

// MARK: - StoreSizeConfig

struct StoreSizeConfig: Codable, Equatable, Hashable {
    let name: String
    let width: Int
    let height: Int
    let modelIdentifier: String

    enum CodingKeys: String, CodingKey {
        case name, width, height
        case modelIdentifier = "modelIndentifier"   // JSON has this typo
    }

    var pixelSize: CGSize { CGSize(width: width, height: height) }
    var displayName: String { name }
    var isPortrait: Bool { height > width }
    var aspectRatio: CGFloat { CGFloat(width) / CGFloat(height) }
    var filenameStem: String { modelIdentifier }
}

// MARK: - DeviceModelEntry

struct DeviceModelEntry: Codable {
    let title: String
    let imageName: String
    let modelName: String       // USDZ filename without extension
    let emissionSize: [Int]     // [width, height] of screen texture area
    let actualSize: [Int]       // [width, height] of model display footprint
    let shouldFlip: Bool

    var usdzURL: URL? {
        Bundle.main.url(forResource: modelName, withExtension: "usdz", subdirectory: "Resources")
    }

    var emissionCGSize: CGSize {
        CGSize(width: emissionSize[0], height: emissionSize[1])
    }

    var isPortrait: Bool { actualSize[1] > actualSize[0] }
    var displayName: String { title }
}

// MARK: - TemplateLayoutConfig

struct TemplateLayoutConfig: Codable {
    let name: String
    let sampleImage: String
    let processorModels: [ProcessorModel]

    struct ProcessorModel: Codable {
        let sceneModel: SceneModel
        let textModels: [TextModel]?
        let imageModles: [ImageModel]?  // JSON typo preserved

        struct SceneModel: Codable {
            let backGoundColor: String  // JSON typo preserved
            let eulerAngle: [Double]
            let scale: [Double]
            let tranlate: [Double]      // JSON typo preserved
        }

        struct TextModel: Codable {
            let text: String
            let fontName: String
            let fontSize: Double
            let textColor: String
            let centerPosition: [Double]
            let angle: Double
        }

        struct ImageModel: Codable {
            let imageName: String
            let centerPosition: [Double]
            let angle: Double
        }
    }
}

// MARK: - ConfigStore

class ConfigStore {

    static let shared = ConfigStore()

    private(set) var sizes: [StoreSizeConfig] = []
    private(set) var deviceModelsByCategory: [String: [DeviceModelEntry]] = [:]
    private(set) var templateLayouts: [TemplateLayoutConfig] = []

    var allDeviceEntries: [DeviceModelEntry] {
        sizes.flatMap { deviceModelsByCategory[$0.modelIdentifier] ?? [] }
    }

    func size(named name: String) -> StoreSizeConfig? {
        sizes.first { $0.name == name }
    }

    func deviceEntry(forModelName name: String) -> DeviceModelEntry? {
        allDeviceEntries.first { $0.modelName == name }
    }

    func deviceEntries(for size: StoreSizeConfig) -> [DeviceModelEntry] {
        deviceModelsByCategory[size.modelIdentifier] ?? []
    }

    var defaultSize: StoreSizeConfig {
        sizes.first ?? StoreSizeConfig(
            name: "6.5 inch iPhone(1242x2688)", width: 1242, height: 2688,
            modelIdentifier: "6.5inch"
        )
    }

    var defaultModelName: String {
        allDeviceEntries.first?.modelName ?? ""
    }

    private init() { load() }

    private func load() {
        sizes = loadJSON("SizeConfig") ?? []
        deviceModelsByCategory = loadJSON("DeviceModelConfig") ?? [:]
        templateLayouts = loadJSON("TemplateModelConfig") ?? []
    }

    private func loadJSON<T: Decodable>(_ resourceName: String) -> T? {
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "json",
                                        subdirectory: "Resources"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
