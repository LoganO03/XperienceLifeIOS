import Foundation
import SwiftUI

// MARK: - Data models sent to Unity

struct StatBlockDTO: Codable {
    var health: Int
    var stamina: Int
    var strength: Int
    var magic: Int
    var intellect: Int
}

struct AppearanceDTO: Codable {
    var skinColor: [Float]      // [r, g, b] 0–1
    var eyeColor: [Float]
    var hairColor: [Float]
    var hairStyleIndex: Int
    var shirtColor: [Float]
    var pantsColor: [Float]
    var shoesColor: [Float]
    var hasShirt: Bool
    var hasPants: Bool
    var hasShoes: Bool
}

struct LaunchConfigDTO: Codable {
    var scene: String
    var stats: StatBlockDTO
    var appearance: AppearanceDTO
}

// MARK: - Utility

#if canImport(UIKit)
import UIKit
#endif

/// Convert SwiftUI Color → [Float r,g,b]
func rgbArray(from color: Color) -> [Float] {
    #if canImport(UIKit)
    let uiColor = UIColor(color)
    var r: CGFloat = 0
    var g: CGFloat = 0
    var b: CGFloat = 0
    var a: CGFloat = 0
    uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
    return [Float(r), Float(g), Float(b)]
    #else
    return [1.0, 1.0, 1.0]  // fallback (preview, etc.)
    #endif
}
