import SwiftUI
import HealthKit

// MARK: - RuneScape-style XP helpers (shared)

fileprivate func xpForLevel(_ level: Int) -> Int {
    // Total XP required to REACH a given level.
    // Classic RS-style-ish formula:
    // points = sum_{lvl=1}^{level-1} floor(lvl + 300 * 2^(lvl/7))
    // xp = floor(points / 4)
    if level <= 1 { return 0 }

    var points: Double = 0
    for lvl in 1..<level {
        points += floor(Double(lvl) + 300.0 * pow(2.0, Double(lvl) / 7.0))
    }
    return Int(floor(points / 4.0))
}

fileprivate func levelFromXP(_ xp: Int, maxLevel: Int = 120) -> Int {
    // Find highest level such that xp >= xpForLevel(level)
    var lvl = 1
    while lvl < maxLevel {
        let nextLevel = lvl + 1
        let needed = xpForLevel(nextLevel)
        if xp >= needed {
            lvl = nextLevel
        } else {
            break
        }
    }
    return lvl
}

// MARK: - Stat Menu (lifetime XP system)

struct StatMenu: View {

    // Use the same HealthManager as TrackerMenu
    @StateObject private var healthManager = HealthManager()

    // Daily manual trackers
    @AppStorage("trackedNonFic") private var trackedNonFic = 0
    @AppStorage("trackedFic")    private var trackedFic = 0
    @AppStorage("trackedRel")    private var trackedRel = 0
    @AppStorage("trackedMed")    private var trackedMed = 0
    @AppStorage("trackedLang")   private var trackedLang = 0
    @AppStorage("trackedCalIn")  private var trackedCalIn = 0

    // Goals (same keys as GoalMenu)
    @AppStorage("steps")        private var stepsGoal = 10000
    @AppStorage("calOut")       private var calOutGoal = 500
    @AppStorage("exercise")     private var exerciseGoal = 60
    @AppStorage("nonFicPages")  private var nonFicGoal = 10
    @AppStorage("ficPages")     private var ficGoal = 20
    @AppStorage("relPages")     private var relGoal = 5
    @AppStorage("medTime")      private var medGoal = 10
    @AppStorage("langLes")      private var langGoal = 2
    @AppStorage("calIn")        private var calInGoal = 1800
    @AppStorage("sleep")        private var sleepGoal = 8

    // ---------- XP POOLS (NEVER RESET UNLESS YOU ADD A RESET BUTTON) ----------

    @AppStorage("xpHealth")    private var xpHealth = 0
    @AppStorage("xpStamina")   private var xpStamina = 0
    @AppStorage("xpStrength")  private var xpStrength = 0
    @AppStorage("xpMagic")     private var xpMagic = 0
    @AppStorage("xpIntellect") private var xpIntellect = 0

    // ---------- LEVELS DERIVED FROM XP (USED BY GAME / UNITY) ----------

    @AppStorage("statHealth")    private var statHealth = 1
    @AppStorage("statStamina")   private var statStamina = 1
    @AppStorage("statStrength")  private var statStrength = 1
    @AppStorage("statMagic")     private var statMagic = 1
    @AppStorage("statIntellect") private var statIntellect = 1

    // ---------- SNAPSHOTS TO AVOID DOUBLE COUNTING ----------

    @AppStorage("statsLastStepsToday")           private var lastStepsToday = 0
    @AppStorage("statsLastActiveEnergyToday")    private var lastActiveEnergyToday = 0
    @AppStorage("statsLastExerciseMinutesToday") private var lastExerciseMinutesToday = 0
    @AppStorage("statsLastSleepHoursLastNight")  private var lastSleepHoursLastNight = 0

    @AppStorage("statsLastTrackedNonFic") private var lastTrackedNonFic = 0
    @AppStorage("statsLastTrackedFic")    private var lastTrackedFic = 0
    @AppStorage("statsLastTrackedRel")    private var lastTrackedRel = 0
    @AppStorage("statsLastTrackedMed")    private var lastTrackedMed = 0
    @AppStorage("statsLastTrackedLang")   private var lastTrackedLang = 0
    @AppStorage("statsLastTrackedCalIn")  private var lastTrackedCalIn = 0

    // MARK: - Helpers

    private func clampNonNegative(_ x: Int) -> Int {
        max(0, x)
    }

    private func clampAllXP() {
        xpHealth    = max(0, xpHealth)
        xpStamina   = max(0, xpStamina)
        xpStrength  = max(0, xpStrength)
        xpMagic     = max(0, xpMagic)
        xpIntellect = max(0, xpIntellect)
    }

    /// Recompute ALL stat levels from their XP using RuneScape-style curve
    private func recalcLevels() {
        statHealth    = levelFromXP(xpHealth)
        statStamina   = levelFromXP(xpStamina)
        statStrength  = levelFromXP(xpStrength)
        statMagic     = levelFromXP(xpMagic)
        statIntellect = levelFromXP(xpIntellect)
    }

    /// Handles possible resets (value dropping), so XP never goes down.
    /// If current < last → treat last as 0 (i.e., new day or reset).
    private func deltaWithResetHandling(current: Int, last: inout Int) -> Int {
        if current < last {
            last = 0
        }
        let delta = max(0, current - last)
        last = current
        return delta
    }

    /// Adjust old value for goal-detection when there's a reset
    private func adjustedOldForGoals(old: Int, current: Int) -> Int {
        if current < old {
            return 0
        }
        return old
    }

    /// XP System Mapping:
    ///
    /// - Steps           → Stamina XP
    /// - Exercise (min)  → Strength XP
    /// - Sleep (hours)   → Health XP
    /// - Calories Out    → Health XP
    /// - Calories In     → Health XP (positive up to goal+100, negative beyond)
    /// - Non-Fic pages   → Intellect XP
    /// - Lang lessons    → Intellect XP
    /// - Fic pages       → Magic XP
    /// - Religious pages → Magic XP
    /// - Meditation (min)→ Magic XP
    ///
    /// Plus goal bonuses for hitting daily goals.
    private func syncFromTracker() {
        // --------- 1) Grab current values ---------

        // HealthKit
        let currentSteps       = healthManager.stepsToday
        let currentCalsOut     = healthManager.activeEnergyBurnedToday
        let currentExerciseMin = healthManager.exerciseMinutesToday
        let currentSleepHours  = healthManager.sleepHoursLastNight

        // Manual trackers
        let currentNonFic = trackedNonFic
        let currentFic    = trackedFic
        let currentRel    = trackedRel
        let currentMed    = trackedMed
        let currentLang   = trackedLang
        let currentCalIn  = trackedCalIn

        // --------- 2) Capture "old" values for goals (before we mutate last*) ---------

        let oldSteps    = lastStepsToday
        let oldCalsOut  = lastActiveEnergyToday
        let oldExercise = lastExerciseMinutesToday
        let oldSleep    = lastSleepHoursLastNight

        let oldNonFic = lastTrackedNonFic
        let oldFic    = lastTrackedFic
        let oldRel    = lastTrackedRel
        let oldMed    = lastTrackedMed
        let oldLang   = lastTrackedLang
        let oldCalIn  = lastTrackedCalIn

        // Adjusted old values for goal crossing (handle resets)
        let oldStepsForGoals    = adjustedOldForGoals(old: oldSteps,    current: currentSteps)
        let oldCalsOutForGoals  = adjustedOldForGoals(old: oldCalsOut,  current: currentCalsOut)
        let oldExerciseForGoals = adjustedOldForGoals(old: oldExercise, current: currentExerciseMin)
        let oldSleepForGoals    = adjustedOldForGoals(old: oldSleep,    current: currentSleepHours)

        let oldNonFicForGoals = adjustedOldForGoals(old: oldNonFic, current: currentNonFic)
        let oldFicForGoals    = adjustedOldForGoals(old: oldFic,    current: currentFic)
        let oldRelForGoals    = adjustedOldForGoals(old: oldRel,    current: currentRel)
        let oldMedForGoals    = adjustedOldForGoals(old: oldMed,    current: currentMed)
        let oldLangForGoals   = adjustedOldForGoals(old: oldLang,   current: currentLang)
        let oldCalInForGoals  = adjustedOldForGoals(old: oldCalIn,  current: currentCalIn)

        // --------- 3) Compute deltas (with reset handling) ---------

        let deltaSteps       = deltaWithResetHandling(current: currentSteps,       last: &lastStepsToday)
        let deltaCalsOut     = deltaWithResetHandling(current: currentCalsOut,     last: &lastActiveEnergyToday)
        let deltaExerciseMin = deltaWithResetHandling(current: currentExerciseMin, last: &lastExerciseMinutesToday)
        let deltaSleepHours  = deltaWithResetHandling(current: currentSleepHours,  last: &lastSleepHoursLastNight)

        let deltaNonFic = deltaWithResetHandling(current: currentNonFic, last: &lastTrackedNonFic)
        let deltaFic    = deltaWithResetHandling(current: currentFic,    last: &lastTrackedFic)
        let deltaRel    = deltaWithResetHandling(current: currentRel,    last: &lastTrackedRel)
        let deltaMed    = deltaWithResetHandling(current: currentMed,    last: &lastTrackedMed)
        let deltaLang   = deltaWithResetHandling(current: currentLang,   last: &lastTrackedLang)
        // Calories in gets special handling, so we won't use deltaWithResetHandling for lastTrackedCalIn here.

        // --------- 4) Base XP gains ---------

        // STAMINA: Steps → 1 XP per 10 steps
        xpStamina += deltaSteps / 10

        // STRENGTH: Exercise minutes → 5 XP per minute
        xpStrength += deltaExerciseMin * 5

        // HEALTH: Sleep hours → 20 XP per hour
        xpHealth += deltaSleepHours * 20

        // HEALTH: Calories out (active energy) → 1 XP per 10 kcal
        xpHealth += deltaCalsOut / 10

        // HEALTH: Calories in
        //
        // Positive XP up to (calInGoal + 100),
        // negative XP beyond that.
        var oldForCalIn = oldCalIn
        if currentCalIn < oldForCalIn {
            oldForCalIn = 0
        }
        let rawDeltaCalIn = max(0, currentCalIn - oldForCalIn)
        let safeLimit     = calInGoal + 100

        let safeRoom  = max(0, safeLimit - oldForCalIn)
        let safeDelta = min(rawDeltaCalIn, safeRoom)
        let overDelta = max(0, rawDeltaCalIn - safeDelta)

        // +1 XP per 10 calories up to goal+100
        xpHealth += safeDelta / 10
        // -1 XP per 20 calories beyond goal+100
        xpHealth -= overDelta / 20

        lastTrackedCalIn = currentCalIn

        // INTELLECT: Non-fiction pages → 4 XP per page
        xpIntellect += deltaNonFic * 4

        // INTELLECT: Language lessons → 50 XP per lesson
        xpIntellect += deltaLang * 50

        // MAGIC: Fiction pages → 4 XP per page
        xpMagic += deltaFic * 4

        // MAGIC: Religious pages → 4 XP per page
        xpMagic += deltaRel * 4

        // MAGIC: Meditation minutes → 5 XP per minute
        xpMagic += deltaMed * 5

        // --------- 5) Goal bonuses (trigger when crossing goal threshold) ---------
        //
        // pattern:
        // if old < goal && current >= goal { xpStat += bonus }

        // Stamina: steps goal
        if oldStepsForGoals < stepsGoal && currentSteps >= stepsGoal {
            xpStamina += 150
        }

        // Strength: exercise goal
        if oldExerciseForGoals < exerciseGoal && currentExerciseMin >= exerciseGoal {
            xpStrength += 150
        }

        // Health: sleep goal
        if oldSleepForGoals < sleepGoal && currentSleepHours >= sleepGoal {
            xpHealth += 150
        }

        // Health: calories OUT goal
        if oldCalsOutForGoals < calOutGoal && currentCalsOut >= calOutGoal {
            xpHealth += 100
        }

        // Health: calories IN goal (hitting your intake goal)
        if oldCalInForGoals < calInGoal && currentCalIn >= calInGoal {
            xpHealth += 100
        }

        // Intellect: non-fiction pages goal
        if oldNonFicForGoals < nonFicGoal && currentNonFic >= nonFicGoal {
            xpIntellect += 100
        }

        // Intellect: language lessons goal
        if oldLangForGoals < langGoal && currentLang >= langGoal {
            xpIntellect += 150
        }

        // Magic: fiction pages goal
        if oldFicForGoals < ficGoal && currentFic >= ficGoal {
            xpMagic += 100
        }

        // Magic: religious pages goal
        if oldRelForGoals < relGoal && currentRel >= relGoal {
            xpMagic += 100
        }

        // Magic: meditation minutes goal
        if oldMedForGoals < medGoal && currentMed >= medGoal {
            xpMagic += 150
        }

        // --------- 6) Clamp XP, recompute levels ---------

        clampAllXP()
        recalcLevels()
    }

    // MARK: - View

    var body: some View {
        ZStack {
            // Background gradient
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

            VStack(spacing: 18) {
                // Header
                VStack(spacing: 6) {
                    Text("Player Stats")
                        .font(.largeTitle.bold())
                        .foregroundColor(.white)
                        .shadow(radius: 10)

                    Text("RuneScape-style levels powered by your real-world XP.\nStats never reset — they only go up.")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.9))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                // Stat cards
                VStack(spacing: 14) {
                    StatXPCard(
                        title: "Health",
                        xp: xpHealth,
                        icon: "heart.fill"
                    )
                    StatXPCard(
                        title: "Stamina",
                        xp: xpStamina,
                        icon: "bolt.fill"
                    )
                    StatXPCard(
                        title: "Strength",
                        xp: xpStrength,
                        icon: "dumbbell.fill"
                    )
                    StatXPCard(
                        title: "Magic",
                        xp: xpMagic,
                        icon: "sparkles"
                    )
                    StatXPCard(
                        title: "Intellect",
                        xp: xpIntellect,
                        icon: "brain.head.profile"
                    )
                }

                // Quick info about what gives what XP
                VStack(alignment: .leading, spacing: 4) {
                    Text("XP Sources")
                        .font(.headline)
                        .foregroundColor(.white)

                    Text("""
                         • Stamina: Steps (goal bonus at \(stepsGoal))
                         • Strength: Exercise minutes (goal bonus at \(exerciseGoal) min)
                         • Health: Sleep hours, Calories burned, Calories eaten (with penalties if far over goal)
                         • Intellect: Non-fiction pages, Language lessons
                         • Magic: Fiction pages, Religious pages, Meditation time
                         """)
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.9))
                }
                .padding()
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(.white.opacity(0.18), lineWidth: 1)
                )
                .shadow(radius: 6, y: 3)

                // Sync button
                Button {
                    syncFromTracker()
                } label: {
                    Label("Update from Tracker", systemImage: "arrow.triangle.2.circlepath")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.2))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .tint(.navyBlue)
                .padding(.top, 4)

                Spacer()
            }
            .padding()
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            // Load today's HealthKit data for when you press "Update from Tracker"
            healthManager.fetchAllToday()
            // Make sure levels match any existing XP
            recalcLevels()
        }
    }
}

// MARK: - Stat XP Card (RuneScape-style progress)

struct StatXPCard: View {
    let title: String
    let xp: Int
    let icon: String    // SF Symbol

    private var currentLevel: Int {
        levelFromXP(xp)
    }

    private var currentLevelXP: Int {
        xpForLevel(currentLevel)
    }

    private var nextLevelXP: Int {
        xpForLevel(currentLevel + 1)
    }

    private var xpIntoLevel: Int {
        max(0, xp - currentLevelXP)
    }

    private var xpNeededForNext: Int {
        max(1, nextLevelXP - currentLevelXP)
    }

    private var progressToNextLevel: Double {
        Double(xpIntoLevel) / Double(xpNeededForNext)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: icon)
                        .font(.title3)
                        .frame(width: 32, height: 32)
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.headline)
                        Text("Level \(currentLevel)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(xp) XP")
                        .font(.subheadline.bold())
                        .monospacedDigit()

                    Text("\(xpIntoLevel)/\(xpNeededForNext) XP to next level")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            ProgressView(value: progressToNextLevel)
                .tint(.limeGreen)
        }
        .padding(14)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        )
        .shadow(radius: 6, y: 3)
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        StatMenu()
    }
}
