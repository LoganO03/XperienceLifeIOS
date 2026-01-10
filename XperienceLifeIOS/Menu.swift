import SwiftUI

// MARK: - App Colors

extension Color {
    static let navyBlue = Color(
        red: 10 / 255,
        green: 25 / 255,
        blue: 47 / 255
    )

    static let limeGreen = Color(
        red: 180 / 255,
        green: 240 / 255,
        blue: 90 / 255
    )
}


// MARK: - Main Menu View

struct Menu: View {
    @AppStorage("statHealth")    private var statHealth = 1
    @AppStorage("statStamina")   private var statStamina = 1
    @AppStorage("statStrength")  private var statStrength = 1
    @AppStorage("statMagic")     private var statMagic = 1
    @AppStorage("statIntellect") private var statIntellect = 1

    // Skin
    @AppStorage("skinR") private var skinR: Double = 1.0
    @AppStorage("skinG") private var skinG: Double = 0.86
    @AppStorage("skinB") private var skinB: Double = 0.72
    private var skinColor: Color { Color(red: skinR, green: skinG, blue: skinB) }

    // Eyes
    @AppStorage("eyeR") private var eyeR: Double = 0.2
    @AppStorage("eyeG") private var eyeG: Double = 0.5
    @AppStorage("eyeB") private var eyeB: Double = 0.8
    private var eyeColor: Color { Color(red: eyeR, green: eyeG, blue: eyeB) }

    // Hair
    @AppStorage("hairR") private var hairR: Double = 0.1
    @AppStorage("hairG") private var hairG: Double = 0.05
    @AppStorage("hairB") private var hairB: Double = 0.02
    private var hairColor: Color { Color(red: hairR, green: hairG, blue: hairB) }

    @AppStorage("hairStyleIndex") private var hairStyleIndex: Int = 0

    // Shirt
    @AppStorage("shirtR") private var shirtR: Double = 0.2
    @AppStorage("shirtG") private var shirtG: Double = 0.6
    @AppStorage("shirtB") private var shirtB: Double = 0.9
    private var shirtColor: Color { Color(red: shirtR, green: shirtG, blue: shirtB) }
    @AppStorage("hasShirt") private var hasShirt: Bool = true

    // Pants
    @AppStorage("pantsR") private var pantsR: Double = 0.1
    @AppStorage("pantsG") private var pantsG: Double = 0.1
    @AppStorage("pantsB") private var pantsB: Double = 0.1
    private var pantsColor: Color { Color(red: pantsR, green: pantsG, blue: pantsB) }
    @AppStorage("hasPants") private var hasPants: Bool = true

    // Shoes
    @AppStorage("shoesR") private var shoesR: Double = 0.0
    @AppStorage("shoesG") private var shoesG: Double = 0.0
    @AppStorage("shoesB") private var shoesB: Double = 0.0
    private var shoesColor: Color { Color(red: shoesR, green: shoesG, blue: shoesB) }
    @AppStorage("hasShoes") private var hasShoes: Bool = true
    
    
    var body: some View {
        
        
        
        NavigationStack {
            ZStack {
                // Background Gradient
                LinearGradient(
                    gradient: Gradient(stops: [
                        .init(color: .limeGreen, location: 0.0),
                        .init(color: .limeGreen.opacity(0.9), location: 0.35),
                        .init(color: .navyBlue.opacity(0.85), location: 0.7),
                        .init(color: .navyBlue, location: 1.0)
                    ]),
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 6) {
                        Text("Player Dashboard")
                            .font(.largeTitle.bold())
                            .foregroundColor(.white)
                            .shadow(radius: 10)

                        Text("Manage your tracker, goals, stats, and more.")
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.85))
                            .multilineTextAlignment(.center)
                    }

                    // Main menu buttons
                    VStack(spacing: 16) {
                        MenuNavItem(
                            title: "Tracker",
                            subtitle: "Daily progress & logging",
                            systemImage: "figure.walk.motion"
                        ) {
                            TrackerMenu()
                        }

                        MenuNavItem(
                            title: "Goals",
                            subtitle: "View & edit your goals",
                            systemImage: "target"
                        ) {
                            GoalMenu()
                        }

                        MenuNavItem(
                            title: "Stats",
                            subtitle: "Player Levels",
                            systemImage: "chart.bar.xaxis"
                        ) {
                            StatMenu()
                        }
                    }
                    .tint(.navyBlue)

                    // Secondary actions
                    VStack(spacing: 12) {
                        MenuPlainButton(
                            title: "Customize Player",
                            systemImage: "person.crop.circle.badge.plus"
                        ) {
                            let json = makeLaunchConfigJSON(
                                sceneName: "CharacterCustomizerScene",
                                statHealth: statHealth,
                                statStamina: statStamina,
                                statStrength: statStrength,
                                statMagic: statMagic,
                                statIntellect: statIntellect,
                                skin: skinColor,
                                eye: eyeColor,
                                hair: hairColor,
                                hairStyleIndex: hairStyleIndex,
                                shirt: shirtColor, hasShirt: hasShirt,
                                pants: pantsColor, hasPants: hasPants,
                                shoes: shoesColor, hasShoes: hasShoes
                            )

                            UnityManager.shared.showUnity(withConfig: json)

                        }
                        MenuPlainButton(
                            title: "Play",
                            systemImage: "gamecontroller"
                        ) {
                            let json = makeLaunchConfigJSON(
                                sceneName: "level 1",      // exact Unity scene name
                                statHealth: statHealth,
                                statStamina: statStamina,
                                statStrength: statStrength,
                                statMagic: statMagic,
                                statIntellect: statIntellect,
                                skin: skinColor,
                                eye: eyeColor,
                                hair: hairColor,
                                hairStyleIndex: hairStyleIndex,
                                shirt: shirtColor, hasShirt: hasShirt,
                                pants: pantsColor, hasPants: hasPants,
                                shoes: shoesColor, hasShoes: hasShoes
                            )

                            UnityManager.shared.showUnity(withConfig: json)
                        }


                    }

                    Spacer()
                }
                .padding()
            }
            .navigationBarBackButtonHidden(true)
        }
    }
}

// MARK: - Reusable Components

struct MenuNavItem<Destination: View>: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let destination: () -> Destination

    var body: some View {
        NavigationLink(destination: destination()) {
            HStack(spacing: 16) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding()
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(.white.opacity(0.15), lineWidth: 1)
            )
            .shadow(radius: 6, y: 3)
        }
        .buttonStyle(.plain)
    }
}

struct MenuPlainButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                Text(title)
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#Preview {
    Menu()
}
