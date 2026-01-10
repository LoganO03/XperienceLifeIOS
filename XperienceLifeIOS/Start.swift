//
//  Start.swift
//  XperienceLifeIOS
//
//  Created by Logan O'Roark on 10/21/25.
//
import SwiftUI

struct Start: View {
    var body: some View {
        NavigationStack {
            ZStack {
                // Background gradient (same vibe as Menu/Tracker)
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

                VStack(spacing: 28) {
                    Spacer()

                    // Logo
                    Image("XL Logo final")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 500)
                        .shadow(radius: 16, y: 8)

                    // Title + subtitle
                   

                    // Start button
                    NavigationLink {
                        Menu()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "play.fill")
                            Text("Get Started")
                                .fontWeight(.semibold)
                        }
                        .font(.headline)
                        .padding(.horizontal, 36)
                        .padding(.vertical, 14)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(Color.white.opacity(0.3), lineWidth: 1)
                        )
                        .shadow(radius: 12, y: 6)
                    }
                    .tint(.white)
                    .padding(.top, 8)

                    Spacer()

                    // Footer
                    Text("A Project by Logan O'Roark Hendrix College")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.7))
                        .padding(.bottom, 12)
                }
                .padding()
            }
        }
    }
}

#Preview {
    Start()
}
