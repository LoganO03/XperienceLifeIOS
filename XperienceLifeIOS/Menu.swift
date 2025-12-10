//
//  Menu.swift
//  XperienceLifeIOS
//
//  Created by Logan O'Roark on 10/22/25.
//
/*
import SwiftUI

struct Menu: View {
    var body: some View {
        NavigationView {
            VStack{
                NavigationLink(destination: TrackerMenu()){
                    Text("Tracker")
                }
                NavigationLink(destination: GoalMenu()){
                    Text("Goal")
                }
                NavigationLink(destination: StatMenu()){
                    Text("Stats")
                }
                Button("Customize Player"){
                    
                }
                Button("Item Select"){
                    
                }
            }
            
        }
        .navigationBarBackButtonHidden(true)
    }
}

#Preview{
    Menu()
}
*/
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
                            subtitle: "Player Analytics",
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
                            // TODO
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
