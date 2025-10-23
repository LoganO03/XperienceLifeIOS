//
//  GoalMenu.swift
//  XperienceLifeIOS
//
//  Created by Logan O'Roark on 10/23/25.
//

import HealthKit
import SwiftUI

struct Goal: Identifiable {

    let id = UUID()

    var name: String

    var target: Int

    var isEditing: Bool = false

}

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

    init() {

        _goals = State(initialValue: [
            Goal(name: "Steps", target: $steps.wrappedValue),

            Goal(name: "Calories Burned", target: $calOut.wrappedValue),

            Goal(name: "Exercise Time (Min)", target: $exercise.wrappedValue),

            Goal(name: "Non-Fiction Pages", target: $nonFicPages.wrappedValue),

            Goal(name: "Fiction Pages", target: $ficPages.wrappedValue),

            Goal(name: "Religious Pages", target: $relPages.wrappedValue),

            Goal(name: "Meditation Time (Min)", target: $medTime.wrappedValue),

            Goal(name: "Language Lessons", target: $langLes.wrappedValue),

            Goal(name: "Food Intake (Cal)", target: $calIn.wrappedValue),

            Goal(name: "Sleep (Hr)", target: $sleep.wrappedValue),

        ])

    }

    var body: some View {

        NavigationView {

            List {

                ForEach($goals) { $goal in

                    HStack {

                        Text(goal.name)

                            .font(.headline)

                        Spacer()

                        if goal.isEditing {

                            TextField("", value: $goal.target, format: .number)

                                .textFieldStyle(RoundedBorderTextFieldStyle())

                                .keyboardType(.numberPad)

                                .frame(width: 70)

                            Button("Done") {

                                updateAppStorage(for: goal.name, to: goal.target)
                                goal.isEditing = false

                            }

                            .buttonStyle(.borderedProminent)

                        } else {

                            Text("\(goal.target)")

                                .font(.body)

                                .foregroundColor(.secondary)

                            Button("Edit") {

                                goal.isEditing = true

                            }

                            .buttonStyle(.bordered)

                        }

                    }

                    .padding(.vertical, 8)

                }

            }

            .navigationTitle("My Goals")
            .onAppear{
                syncGoalsFromStorage()
            }

        }

    }
    private func syncGoalsFromStorage() {
            for i in goals.indices {
                switch goals[i].name {
                case "Steps": goals[i].target = steps
                case "Calories Burned": goals[i].target = calOut
                case "Exercise Time (Min)": goals[i].target = exercise
                case "Non-Fiction Pages": goals[i].target = nonFicPages
                case "Fiction Pages": goals[i].target = ficPages
                case "Religious Pages": goals[i].target = relPages
                case "Meditation Time (Min)": goals[i].target = medTime
                case "Language Lessons": goals[i].target = langLes
                case "Food Intake (Cal)": goals[i].target = calIn
                case "Sleep (Hr)": goals[i].target = sleep
                default: break
                }
            }
        }

        private func updateAppStorage(for name: String, to value: Int) {
            switch name {
            case "Steps": steps = value
            case "Calories Burned": calOut = value
            case "Exercise Time (Min)": exercise = value
            case "Non-Fiction Pages": nonFicPages = value
            case "Fiction Pages": ficPages = value
            case "Religious Pages": relPages = value
            case "Meditation Time (Min)": medTime = value
            case "Language Lessons": langLes = value
            case "Food Intake (Cal)": calIn = value
            case "Sleep (Hr)": sleep = value
            default: break
            }
        }

}




#Preview {
    GoalMenu()
}
