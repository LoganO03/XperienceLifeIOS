//  GoalMenu.swift
//  XperienceLifeIOS
//
//  Created by Logan O'Roark on 10/23/25.
//

import HealthKit
import SwiftUI


// MARK: - Goal Model

struct Goal: Identifiable {
    let id = UUID()
    var name: String
    var target: Int
    var isEditing: Bool = false
}

// MARK: - Goal Menu

struct GoalMenu: View {

    @AppStorage("steps") var steps = 10000
    @AppStorage("calOut") var calOut = 500
    @AppStorage("exercise") var exercise = 60
    @AppStorage("nonFicPages") var nonFicPages = 10
    @AppStorage("ficPages") var ficPages = 20
    @AppStorage("relPages") var relPages = 5
    @AppStorage("medTime") var medTime = 10
    @AppStorage("langLes") var langLes = 2
    @AppStorage("calIn") var calIn = 1800
    @AppStorage("sleep") var sleep = 8

    @State private var goals: [Goal] = []
    // Track which goal is being edited (if any)
    @State private var editingGoalID: UUID? = nil

    init() {
        _goals = State(initialValue: [
            Goal(name: "Steps",                 target: steps),
            Goal(name: "Calories Burned",       target: calOut),
            Goal(name: "Exercise Time (Min)",   target: exercise),
            Goal(name: "Non-Fiction Pages",     target: nonFicPages),
            Goal(name: "Fiction Pages",         target: ficPages),
            Goal(name: "Religious Pages",       target: relPages),
            Goal(name: "Meditation Time (Min)", target: medTime),
            Goal(name: "Language Lessons",      target: langLes),
            Goal(name: "Food Intake (Cal)",     target: calIn),
            Goal(name: "Sleep (Hr)",            target: sleep)
        ])
    }

    var body: some View {
        ZStack {
            // 🌈 Background Gradient (top → bottom)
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

            VStack(spacing: 12) {
                Text("My Goals")
                    .font(.largeTitle.bold())
                    .foregroundColor(.white)
                    .shadow(radius: 10)
                    .padding(.top, 8)

                List {
                    ForEach($goals) { $goal in
                        let isEditingThisRow = (editingGoalID == goal.id)

                        HStack {
                            Text(goal.name)
                                .font(.headline)

                            Spacer()

                            if isEditingThisRow {
                                TextField("", value: $goal.target, format: .number)
                                    .textFieldStyle(.roundedBorder)
                                    .keyboardType(.numberPad)
                                    .frame(width: 80)

                                Button("Done") {
                                    updateAppStorage(for: goal.name, to: goal.target)
                                    goal.isEditing = false
                                    editingGoalID = nil
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.navyBlue)
                            } else {
                                Text("\(goal.target)")
                                    .foregroundColor(.secondary)

                                Button("Edit") {
                                    // Set this as the ONLY editing row
                                    for i in goals.indices {
                                        goals[i].isEditing = (goals[i].id == goal.id)
                                    }
                                    editingGoalID = goal.id
                                }
                                .buttonStyle(.bordered)
                                // Disable Edit when any row is in edit mode
                                .disabled(editingGoalID != nil)
                            }
                        }
                        .padding(.vertical, 8)
                        .padding(.horizontal, 4)
                        // 🧊 Glass card style
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18)
                                .stroke(.white.opacity(0.18), lineWidth: 1)
                        )
                        .shadow(radius: 6, y: 3)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        // Disable taps on all non-editing rows while editing
                        .disabled(editingGoalID != nil && !isEditingThisRow)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(Color.clear)
            }
            .padding(.horizontal)

            // Optional: Dim background while editing to reinforce "locked" state
            if editingGoalID != nil {
                Color.black.opacity(0.15)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .onAppear {
            editingGoalID = nil
            syncGoalsFromStorage()
        }
    }

    // MARK: - Helpers

    private func syncGoalsFromStorage() {
        for i in goals.indices {
            switch goals[i].name {
            case "Steps":                     goals[i].target = steps
            case "Calories Burned":           goals[i].target = calOut
            case "Exercise Time (Min)":       goals[i].target = exercise
            case "Non-Fiction Pages":         goals[i].target = nonFicPages
            case "Fiction Pages":             goals[i].target = ficPages
            case "Religious Pages":           goals[i].target = relPages
            case "Meditation Time (Min)":     goals[i].target = medTime
            case "Language Lessons":          goals[i].target = langLes
            case "Food Intake (Cal)":         goals[i].target = calIn
            case "Sleep (Hr)":                goals[i].target = sleep
            default: break
            }
        }
    }

    private func updateAppStorage(for name: String, to value: Int) {
        switch name {
        case "Steps":                     steps = value
        case "Calories Burned":           calOut = value
        case "Exercise Time (Min)":       exercise = value
        case "Non-Fiction Pages":         nonFicPages = value
        case "Fiction Pages":             ficPages = value
        case "Religious Pages":           relPages = value
        case "Meditation Time (Min)":     medTime = value
        case "Language Lessons":          langLes = value
        case "Food Intake (Cal)":         calIn = value
        case "Sleep (Hr)":                sleep = value
        default: break
        }
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        GoalMenu()
    }
}
