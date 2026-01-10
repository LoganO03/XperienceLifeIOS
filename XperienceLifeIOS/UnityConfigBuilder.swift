import Foundation
import SwiftUI

/// Build JSON sent to Unity's NativeBridge.StartGameWithConfig.
func makeLaunchConfigJSON(
    sceneName: String,
    statHealth: Int,
    statStamina: Int,
    statStrength: Int,
    statMagic: Int,
    statIntellect: Int,
    skin: Color,
    eye: Color,
    hair: Color,
    hairStyleIndex: Int,
    shirt: Color,
    hasShirt: Bool,
    pants: Color,
    hasPants: Bool,
    shoes: Color,
    hasShoes: Bool
) -> String {

    // 1. Stats
    let stats = StatBlockDTO(
        health: statHealth,
        stamina: statStamina,
        strength: statStrength,
        magic: statMagic,
        intellect: statIntellect
    )

    // 2. Appearance
    let appearance = AppearanceDTO(
        skinColor: rgbArray(from: skin),
        eyeColor: rgbArray(from: eye),
        hairColor: rgbArray(from: hair),
        hairStyleIndex: hairStyleIndex,
        shirtColor: rgbArray(from: shirt),
        pantsColor: rgbArray(from: pants),
        shoesColor: rgbArray(from: shoes),
        hasShirt: hasShirt,
        hasPants: hasPants,
        hasShoes: hasShoes
    )

    // 3. Full config model
    let config = LaunchConfigDTO(
        scene: sceneName,
        stats: stats,
        appearance: appearance
    )

    // 4. Compact JSON encoding
    let encoder = JSONEncoder()
    encoder.outputFormatting = []  // compact

    guard let data = try? encoder.encode(config),
          let json = String(data: data, encoding: .utf8) else {
        return "{}"
    }

    return json
}
