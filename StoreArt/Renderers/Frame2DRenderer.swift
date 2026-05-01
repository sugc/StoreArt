import AppKit
import CoreGraphics

// MARK: - Frame2DRenderer
// Stub — device frames now rendered exclusively via Frame3DRenderer (USDZ path).

class Frame2DRenderer {
    func render(
        modelName: String,
        screenImage: NSImage?,
        showReflection: Bool,
        showShadow: Bool,
        in rect: CGRect,
        context ctx: CGContext
    ) {
        // No-op: 3D renderer handles all device frame rendering.
    }
}
