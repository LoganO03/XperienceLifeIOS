import HealthKit
import SwiftUI
import Combine

// MARK: - Health Manager

@MainActor
class HealthManager: ObservableObject {
    private let healthStore = HKHealthStore()

    @Published var stepsToday: Int = 0
    @Published var activeEnergyBurnedToday: Int = 0    // calories
    @Published var exerciseMinutesToday: Int = 0       // minutes
    @Published var sleepHoursLastNight: Int = 0        // hours (rounded)

    @Published var lastHealthUpdate: Date? = nil
    /// nil = not decided yet, true = granted, false = denied or unavailable
    @Published var hasHealthPermission: Bool? = nil

    init() {
        requestAuthorization()
    }

    // MARK: - Authorization

    private func requestAuthorization() {
        guard HKHealthStore.isHealthDataAvailable() else {
            hasHealthPermission = false
            return
        }

        let readTypes: Set<HKObjectType> = [
            HKObjectType.quantityType(forIdentifier: .stepCount)!,
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .appleExerciseTime)!,
            HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
        ]

        healthStore.requestAuthorization(toShare: nil, read: readTypes) { [weak self] success, _ in
            Task { @MainActor in
                guard let self else { return }
                if success {
                    self.hasHealthPermission = true
                    self.fetchAllToday()
                } else {
                    self.hasHealthPermission = false
                }
            }
        }
    }

    // MARK: - Public refresh

    func fetchAllToday() {
        fetchStepsToday()
        fetchActiveEnergyToday()
        fetchExerciseToday()
        fetchSleepLastNight()
        lastHealthUpdate = Date()
    }

    // MARK: - Common day predicate

    private var todayBounds: (start: Date, end: Date) {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        return (startOfDay, endOfDay)
    }

    private var todayPredicate: NSPredicate {
        let bounds = todayBounds
        return HKQuery.predicateForSamples(
            withStart: bounds.start,
            end: bounds.end,
            options: [.strictStartDate, .strictEndDate]
        )
    }

    // MARK: - Generic cumulative query helper

    private func fetchCumulativeQuantity(
        identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        predicate: NSPredicate,
        assign: @escaping (Int) -> Void
    ) {
        guard let quantityType = HKQuantityType.quantityType(forIdentifier: identifier) else { return }

        let query = HKStatisticsQuery(
            quantityType: quantityType,
            quantitySamplePredicate: predicate,
            options: .cumulativeSum
        ) { _, statistics, _ in
            guard let sum = statistics?.sumQuantity() else { return }
            let rawValue = sum.doubleValue(for: unit)
            let intValue = Int(rawValue.rounded())  // round to be closer to Health app

            DispatchQueue.main.async {
                assign(intValue)
            }
        }

        healthStore.execute(query)
    }

    // MARK: - Steps

    private func fetchStepsToday() {
        fetchCumulativeQuantity(
            identifier: .stepCount,
            unit: HKUnit.count(),
            predicate: todayPredicate
        ) { [weak self] steps in
            self?.stepsToday = steps
        }
    }

    // MARK: - Active Energy

    private func fetchActiveEnergyToday() {
        fetchCumulativeQuantity(
            identifier: .activeEnergyBurned,
            unit: HKUnit.kilocalorie(),
            predicate: todayPredicate
        ) { [weak self] cals in
            self?.activeEnergyBurnedToday = cals
        }
    }

    // MARK: - Exercise Minutes

    private func fetchExerciseToday() {
        guard let quantityType = HKQuantityType.quantityType(forIdentifier: .appleExerciseTime) else { return }

        let query = HKStatisticsQuery(
            quantityType: quantityType,
            quantitySamplePredicate: todayPredicate,
            options: .cumulativeSum
        ) { [weak self] _, statistics, _ in
            guard let sum = statistics?.sumQuantity() else { return }
            // Seconds → minutes, rounded
            let minutes = Int((sum.doubleValue(for: HKUnit.second()) / 60.0).rounded())
            DispatchQueue.main.async {
                self?.exerciseMinutesToday = minutes
            }
        }

        healthStore.execute(query)
    }

    // MARK: - Sleep (last night total hours)

    private func fetchSleepLastNight() {
        guard let categoryType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return }

        let calendar = Calendar.current
        let now = Date()
        let start = calendar.date(byAdding: .day, value: -1, to: now)!

        let predicate = HKQuery.predicateForSamples(
            withStart: start,
            end: now,
            options: [.strictStartDate, .strictEndDate]
        )

        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)

        let query = HKSampleQuery(
            sampleType: categoryType,
            predicate: predicate,
            limit: HKObjectQueryNoLimit,
            sortDescriptors: [sortDescriptor]
        ) { [weak self] _, samples, _ in
            guard let samples = samples as? [HKCategorySample], !samples.isEmpty else { return }

            var totalSleepSeconds: TimeInterval = 0

            for sample in samples {
                let duration = sample.endDate.timeIntervalSince(sample.startDate)
                totalSleepSeconds += duration
            }

            let hours = Int((totalSleepSeconds / 3600.0).rounded())
            DispatchQueue.main.async {
                self?.sleepHoursLastNight = hours
            }
        }

        healthStore.execute(query)
    }
}

// MARK: - Hour bucket + Page limiter (60 pages/hour)


enum PageCategory: Hashable {
    case nonFiction
    case fiction
    case religious
}

struct HourBucket: Equatable {
    let year: Int
    let month: Int
    let day: Int
    let hour: Int
}

final class PageLimiter: ObservableObject {
    private let maxPerHour = 60

    // Per‑category persisted bucket + used
    @AppStorage("pageLimiterNonFictionYear")  private var nfYear  = 0
    @AppStorage("pageLimiterNonFictionMonth") private var nfMonth = 0
    @AppStorage("pageLimiterNonFictionDay")   private var nfDay   = 0
    @AppStorage("pageLimiterNonFictionHour")  private var nfHour  = 0
    @AppStorage("pageLimiterNonFictionUsed")  private var nfUsed  = 0

    @AppStorage("pageLimiterFictionYear")  private var fYear  = 0
    @AppStorage("pageLimiterFictionMonth") private var fMonth = 0
    @AppStorage("pageLimiterFictionDay")   private var fDay   = 0
    @AppStorage("pageLimiterFictionHour")  private var fHour  = 0
    @AppStorage("pageLimiterFictionUsed")  private var fUsed  = 0

    @AppStorage("pageLimiterRelYear")  private var rYear  = 0
    @AppStorage("pageLimiterRelMonth") private var rMonth = 0
    @AppStorage("pageLimiterRelDay")   private var rDay   = 0
    @AppStorage("pageLimiterRelHour")  private var rHour  = 0
    @AppStorage("pageLimiterRelUsed")  private var rUsed  = 0

    // In‑memory mirror (for convenience)
    private var storage: [PageCategory: (bucket: HourBucket, used: Int)] = [:]

    init() {
        loadFromAppStorage()
    }

    private func bucket(for date: Date) -> HourBucket {
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour], from: date)
        return HourBucket(
            year: comps.year ?? 0,
            month: comps.month ?? 0,
            day: comps.day ?? 0,
            hour: comps.hour ?? 0
        )
    }

    // MARK: - AppStorage sync

    private func loadFromAppStorage() {
        storage[.nonFiction] = (
            bucket: HourBucket(year: nfYear, month: nfMonth, day: nfDay, hour: nfHour),
            used: nfUsed
        )
        storage[.fiction] = (
            bucket: HourBucket(year: fYear, month: fMonth, day: fDay, hour: fHour),
            used: fUsed
        )
        storage[.religious] = (
            bucket: HourBucket(year: rYear, month: rMonth, day: rDay, hour: rHour),
            used: rUsed
        )
    }

    private func writeToAppStorage(for category: PageCategory, bucket: HourBucket, used: Int) {
        switch category {
        case .nonFiction:
            nfYear = bucket.year; nfMonth = bucket.month; nfDay = bucket.day; nfHour = bucket.hour
            nfUsed = used
        case .fiction:
            fYear = bucket.year; fMonth = bucket.month; fDay = bucket.day; fHour = bucket.hour
            fUsed = used
        case .religious:
            rYear = bucket.year; rMonth = bucket.month; rDay = bucket.day; rHour = bucket.hour
            rUsed = used
        }
    }

    // MARK: - Core logic (unchanged behavior)

    private func normalize(_ category: PageCategory, now: Date = Date()) {
        let nowBucket = bucket(for: now)
        if let existing = storage[category] {
            if existing.bucket != nowBucket {
                storage[category] = (bucket: nowBucket, used: 0)
                writeToAppStorage(for: category, bucket: nowBucket, used: 0)
            }
        } else {
            storage[category] = (bucket: nowBucket, used: 0)
            writeToAppStorage(for: category, bucket: nowBucket, used: 0)
        }
    }

    func remainingQuota(for category: PageCategory, at date: Date = Date()) -> Int {
        normalize(category, now: date)
        let used = storage[category]?.used ?? 0
        return max(0, maxPerHour - used)
    }

    func allowedIncrement(requested: Int, for category: PageCategory) -> Int {
        let remaining = remainingQuota(for: category)
        return max(0, min(requested, remaining))
    }

    func register(_ count: Int, for category: PageCategory) {
        guard count > 0 else { return }
        let now = Date()
        normalize(category, now: now)
        if var entry = storage[category] {
            entry.used += count
            storage[category] = entry
            writeToAppStorage(for: category, bucket: entry.bucket, used: entry.used)
        } else {
            let b = bucket(for: now)
            storage[category] = (bucket: b, used: count)
            writeToAppStorage(for: category, bucket: b, used: count)
        }
    }
}

// MARK: - Lesson limiter (10 lessons/hour)

final class LessonLimiter: ObservableObject {
    private let maxPerHour = 10

    @AppStorage("lessonLimiterYear")  private var year  = 0
    @AppStorage("lessonLimiterMonth") private var month = 0
    @AppStorage("lessonLimiterDay")   private var day   = 0
    @AppStorage("lessonLimiterHour")  private var hour  = 0
    @AppStorage("lessonLimiterUsed")  private var usedStored = 0

    private var storage: (bucket: HourBucket, used: Int)?

    init() {
        storage = (
            bucket: HourBucket(year: year, month: month, day: day, hour: hour),
            used: usedStored
        )
    }

    private func bucket(for date: Date) -> HourBucket {
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour], from: date)
        return HourBucket(
            year: comps.year ?? 0,
            month: comps.month ?? 0,
            day: comps.day ?? 0,
            hour: comps.hour ?? 0
        )
    }

    private func persist(_ entry: (bucket: HourBucket, used: Int)) {
        year = entry.bucket.year
        month = entry.bucket.month
        day = entry.bucket.day
        hour = entry.bucket.hour
        usedStored = entry.used
    }

    private func normalize(now: Date = Date()) {
        let nowBucket = bucket(for: now)
        if let existing = storage {
            if existing.bucket != nowBucket {
                let entry = (bucket: nowBucket, used: 0)
                storage = entry
                persist(entry)
            }
        } else {
            let entry = (bucket: nowBucket, used: 0)
            storage = entry
            persist(entry)
        }
    }

    func remainingQuota(at date: Date = Date()) -> Int {
        normalize(now: date)
        let used = storage?.used ?? 0
        return max(0, maxPerHour - used)
    }

    func allowedIncrement(requested: Int) -> Int {
        let remaining = remainingQuota()
        return max(0, min(requested, remaining))
    }

    func register(_ count: Int) {
        guard count > 0 else { return }
        let now = Date()
        normalize(now: now)
        if var entry = storage {
            entry.used += count
            storage = entry
            persist(entry)
        } else {
            let entry = (bucket: bucket(for: now), used: count)
            storage = entry
            persist(entry)
        }
    }
}

// MARK: - Tracker Menu

struct TrackerMenu: View {

    // Goals from GoalMenu
    @AppStorage("steps") var stepsGoal = 10000
    @AppStorage("calOut") var calOutGoal = 500
    @AppStorage("exercise") var exerciseGoal = 60
    @AppStorage("nonFicPages") var nonFicGoal = 10
    @AppStorage("ficPages") var ficGoal = 20
    @AppStorage("relPages") var relGoal = 5
    @AppStorage("medTime") var medGoal = 10
    @AppStorage("langLes") var langGoal = 2
    @AppStorage("calIn") var calInGoal = 1800
    @AppStorage("sleep") var sleepGoal = 8

    // Manual trackers
    @AppStorage("trackedNonFic") var trackedNonFic = 0
    @AppStorage("trackedFic") var trackedFic = 0
    @AppStorage("trackedRel") var trackedRel = 0
    @AppStorage("trackedMed") var trackedMed = 0   // total meditation minutes today
    @AppStorage("trackedLang") var trackedLang = 0
    @AppStorage("trackedCalIn") var trackedCalIn = 0

    // RPG stats (0–100) for game side to read
    @AppStorage("statHealth") private var statHealth = 0
    @AppStorage("statStamina") private var statStamina = 0
    @AppStorage("statStrength") private var statStrength = 0
    @AppStorage("statMagic") private var statMagic = 0
    @AppStorage("statIntellect") private var statIntellect = 0

    // Midnight/daily reset marker
    @AppStorage("lastTrackerResetTime") private var lastTrackerResetTime: Double = 0

    @StateObject private var healthManager = HealthManager()
    @StateObject private var pageLimiter = PageLimiter()
    @StateObject private var lessonLimiter = LessonLimiter()

    @Environment(\.scenePhase) private var scenePhase

    // MARK: - Helpers

    private func lastUpdatedLabel(for date: Date?) -> String {
        guard let date else { return "Pull down to sync Health data" }
        let seconds = Date().timeIntervalSince(date)
        let minutes = Int(seconds / 60)

        if minutes < 1 {
            return "Last updated from Health: just now"
        } else if minutes == 1 {
            return "Last updated from Health: 1 minute ago"
        } else if minutes < 60 {
            return "Last updated from Health: \(minutes) minutes ago"
        } else {
            let hours = Int((Double(minutes) / 60.0).rounded())
            if hours == 1 {
                return "Last updated from Health: about 1 hour ago"
            } else {
                return "Last updated from Health: about \(hours) hours ago"
            }
        }
    }

    // MARK: - Daily reset at new calendar day

    private func ensureDailyReset(now: Date = Date()) {
        let lastResetDate = Date(timeIntervalSince1970: lastTrackerResetTime)
        let calendar = Calendar.current

        if !calendar.isDate(lastResetDate, inSameDayAs: now) {
            trackedNonFic = 0
            trackedFic = 0
            trackedRel = 0
            trackedMed = 0
            trackedLang = 0
            trackedCalIn = 0

            lastTrackerResetTime = now.timeIntervalSince1970
        }
    }

    // MARK: - Stats conversion

    private func clamp01(_ x: Double) -> Double {
        max(0, min(1, x))
    }

    private func progress(current: Int, goal: Int) -> Double {
        guard goal > 0 else { return 0 }
        return clamp01(Double(current) / Double(goal))
    }

    /// Map real-world trackers → RPG stats
    /// - Health      ← Calories burned
    /// - Stamina     ← Steps + Sleep
    /// - Strength    ← Exercise time
    /// - Magic       ← Fiction pages + Religious pages + Meditation
    /// - Intellect   ← Non-fiction pages + Language lessons
    private func recalcStats() {
        // Health: calories burned
        let healthP = progress(current: healthManager.activeEnergyBurnedToday,
                               goal: calOutGoal)

        // Stamina: average of steps + sleep
        let stepP  = progress(current: healthManager.stepsToday, goal: stepsGoal)
        let sleepP = progress(current: healthManager.sleepHoursLastNight, goal: sleepGoal)
        let staminaP = (stepP + sleepP) / 2.0

        // Strength: exercise time
        let strengthP = progress(current: healthManager.exerciseMinutesToday,
                                 goal: exerciseGoal)

        // Magic: fiction + religious + meditation
        let ficP = progress(current: trackedFic, goal: ficGoal)
        let relP = progress(current: trackedRel, goal: relGoal)
        let medP = progress(current: trackedMed, goal: medGoal)
        let magicP = (ficP + relP + medP) / 3.0

        // Intellect: non-fiction + language
        let nonFicP = progress(current: trackedNonFic, goal: nonFicGoal)
        let langP   = progress(current: trackedLang,   goal: langGoal)
        let intellectP = (nonFicP + langP) / 2.0

        statHealth    = Int((healthP    * 100).rounded())
        statStamina   = Int((staminaP   * 100).rounded())
        statStrength  = Int((strengthP  * 100).rounded())
        statMagic     = Int((magicP     * 100).rounded())
        statIntellect = Int((intellectP * 100).rounded())
    }

    // MARK: - View

    var body: some View {
        ZStack {
            // Background Gradient (top → bottom)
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
                Text("Today’s Tracker")
                    .font(.largeTitle.bold())
                    .foregroundColor(.white)
                    .shadow(radius: 10)
                    .padding(.top, 8)

                // Status line for Health permission / last updated
                if let permission = healthManager.hasHealthPermission {
                    if permission {
                        Text(lastUpdatedLabel(for: healthManager.lastHealthUpdate))
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.9))
                    } else {
                        Text("Health data not authorized. Check Settings → Privacy & Security → Health.")
                            .font(.caption)
                            .foregroundColor(.yellow)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                } else {
                    Text("Requesting Health permission…")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.8))
                }

                ScrollView {
                    VStack(spacing: 16) {
                        // HEALTHKIT-DRIVEN, READ-ONLY ROWS
                        HealthTrackerRow(
                            title: "Steps",
                            unit: "",
                            value: healthManager.stepsToday,
                            goal: stepsGoal,
                            subtitle: "Synced from Apple Health"
                        )

                        HealthTrackerRow(
                            title: "Calories Burned",
                            unit: " cal",
                            value: healthManager.activeEnergyBurnedToday,
                            goal: calOutGoal,
                            subtitle: "Synced from Apple Health"
                        )

                        HealthTrackerRow(
                            title: "Exercise Time",
                            unit: " min",
                            value: healthManager.exerciseMinutesToday,
                            goal: exerciseGoal,
                            subtitle: "Synced from Apple Health"
                        )

                        HealthTrackerRow(
                            title: "Sleep",
                            unit: " hr",
                            value: healthManager.sleepHoursLastNight,
                            goal: sleepGoal,
                            subtitle: "Last night • Apple Health"
                        )

                        // PAGE-BASED TRACKERS (LIMIT 60 PAGES / HOUR)
                        PageTrackerRow(
                            title: "Non-Fiction Pages",
                            unit: " pages",
                            value: $trackedNonFic,
                            goal: nonFicGoal,
                            step: 2,
                            category: .nonFiction,
                            limiter: pageLimiter
                        )

                        PageTrackerRow(
                            title: "Fiction Pages",
                            unit: " pages",
                            value: $trackedFic,
                            goal: ficGoal,
                            step: 2,
                            category: .fiction,
                            limiter: pageLimiter
                        )

                        PageTrackerRow(
                            title: "Religious Pages",
                            unit: " pages",
                            value: $trackedRel,
                            goal: relGoal,
                            step: 1,
                            category: .religious,
                            limiter: pageLimiter
                        )

                        // MEDITATION: TIMER-BASED (NEAREST MINUTE)
                        MeditationTimerRow(
                            title: "Meditation",
                            goal: medGoal,
                            totalMinutes: $trackedMed
                        )

                        // LANGUAGE LESSONS: LIMIT 10 LESSONS / HOUR
                        LessonTrackerRow(
                            title: "Language Lessons",
                            unit: " lessons",
                            value: $trackedLang,
                            goal: langGoal,
                            step: 1,
                            limiter: lessonLimiter
                        )

                        // OTHER MANUAL TRACKER (NO HOURLY LIMIT)
                        TrackerRow(
                            title: "Food Intake",
                            unit: " cal",
                            value: $trackedCalIn,
                            goal: calInGoal,
                            step: 100
                        )
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 24)
                }
                .refreshable {
                    // Pull-to-refresh Health data & stats
                    healthManager.fetchAllToday()
                    recalcStats()
                }
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            ensureDailyReset()
            healthManager.fetchAllToday()
            recalcStats()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                ensureDailyReset()
                recalcStats()
            }
        }
        // Recalc when manual trackers change
        .onChange(of: trackedNonFic) { _ in recalcStats() }
        .onChange(of: trackedFic) { _ in recalcStats() }
        .onChange(of: trackedRel) { _ in recalcStats() }
        .onChange(of: trackedMed) { _ in recalcStats() }
        .onChange(of: trackedLang) { _ in recalcStats() }
        .onChange(of: trackedCalIn) { _ in recalcStats() }
        // Recalc when HealthKit values change
        .onChange(of: healthManager.stepsToday) { _ in recalcStats() }
        .onChange(of: healthManager.activeEnergyBurnedToday) { _ in recalcStats() }
        .onChange(of: healthManager.exerciseMinutesToday) { _ in recalcStats() }
        .onChange(of: healthManager.sleepHoursLastNight) { _ in recalcStats() }
    }
}

// MARK: - Health (Read-Only) Tracker Row

struct HealthTrackerRow: View {
    let title: String
    let unit: String
    let value: Int
    let goal: Int
    let subtitle: String

    private var clampedProgress: Double {
        guard goal > 0 else { return 0 }
        return min(Double(value), Double(goal))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(value)\(unit)")
                        .font(.subheadline.bold())
                    Text("Goal: \(goal)\(unit)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if goal > 0 {
                ProgressView(value: clampedProgress, total: Double(goal))
                    .tint(.limeGreen)
            } else {
                Text("No goal set")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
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

// MARK: - Page Tracker Row (60 pages per clock hour)

struct PageTrackerRow: View {
    let title: String
    let unit: String
    @Binding var value: Int
    let goal: Int
    let step: Int
    let category: PageCategory
    @ObservedObject var limiter: PageLimiter

    @State private var now = Date()

    private var clampedProgress: Double {
        guard goal > 0 else { return 0 }
        return min(Double(value), Double(goal))
    }

    private var remainingThisHour: Int {
        limiter.remainingQuota(for: category, at: now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.headline)

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(value)\(unit)")
                        .font(.subheadline.bold())
                    Text("Goal: \(goal)\(unit)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if goal > 0 {
                ProgressView(value: clampedProgress, total: Double(goal))
                    .tint(.limeGreen)
            } else {
                Text("No goal set")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text("Limit: 60 pages per hour • \(remainingThisHour) left this hour")
                .font(.caption2)
                .foregroundColor(.secondary)

            HStack(spacing: 8) {
                Button {
                    value = max(0, value - step)
                    // No quota refund on decrement – keeps it strict
                } label: {
                    Image(systemName: "minus")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                Text("\(value)")
                    .font(.body.monospacedDigit())
                    .frame(width: 70)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                Button {
                    let allowed = limiter.allowedIncrement(requested: step, for: category)
                    guard allowed > 0 else { return }
                    value += allowed
                    limiter.register(allowed, for: category)
                } label: {
                    Image(systemName: "plus")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                Spacer()
            }
        }
        .padding(14)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        )
        .shadow(radius: 6, y: 3)
        .onReceive(
            Timer.publish(every: 60, on: .main, in: .common).autoconnect()
        ) { date in
            now = date   // recalculates when hour boundary passes
        }
    }
}

// MARK: - Lesson Tracker Row (10 lessons per clock hour)

struct LessonTrackerRow: View {
    let title: String
    let unit: String
    @Binding var value: Int
    let goal: Int
    let step: Int
    @ObservedObject var limiter: LessonLimiter

    @State private var now = Date()

    private var clampedProgress: Double {
        guard goal > 0 else { return 0 }
        return min(Double(value), Double(goal))
    }

    private var remainingThisHour: Int {
        limiter.remainingQuota(at: now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.headline)

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(value)\(unit)")
                        .font(.subheadline.bold())
                    Text("Goal: \(goal)\(unit)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if goal > 0 {
                ProgressView(value: clampedProgress, total: Double(goal))
                    .tint(.limeGreen)
            } else {
                Text("No goal set")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text("Limit: 10 lessons per hour • \(remainingThisHour) left this hour")
                .font(.caption2)
                .foregroundColor(.secondary)

            HStack(spacing: 8) {
                Button {
                    value = max(0, value - step)
                    // Same idea: no refund to hourly limit
                } label: {
                    Image(systemName: "minus")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                Text("\(value)")
                    .font(.body.monospacedDigit())
                    .frame(width: 70)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                Button {
                    let allowed = limiter.allowedIncrement(requested: step)
                    guard allowed > 0 else { return }
                    value += allowed
                    limiter.register(allowed)
                } label: {
                    Image(systemName: "plus")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                Spacer()
            }
        }
        .padding(14)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        )
        .shadow(radius: 6, y: 3)
        .onReceive(
            Timer.publish(every: 60, on: .main, in: .common).autoconnect()
        ) { date in
            now = date   // refresh hour bucket on the minute
        }
    }
}

// MARK: - Meditation Timer Row (timer-based, nearest minute)

struct MeditationTimerRow: View {
    let title: String
    let goal: Int
    @Binding var totalMinutes: Int   // persisted minutes for today

    @Environment(\.scenePhase) private var scenePhase

    @State private var isRunning: Bool = false
    @State private var sessionStart: Date?
    @State private var liveMinutes: Int = 0

    private var totalWithSession: Int {
        totalMinutes + liveMinutes
    }

    private var clampedProgress: Double {
        guard goal > 0 else { return 0 }
        return min(Double(totalWithSession), Double(goal))
    }

    private func updateLiveMinutes(now: Date = Date()) {
        guard let start = sessionStart else {
            liveMinutes = 0
            return
        }
        let interval = now.timeIntervalSince(start)
        liveMinutes = max(0, Int((interval / 60.0).rounded()))
    }

    private func stopAndCommit(now: Date = Date()) {
        guard isRunning else { return }
        updateLiveMinutes(now: now)
        totalMinutes += liveMinutes
        liveMinutes = 0
        sessionStart = nil
        isRunning = false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.headline)

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(totalWithSession) min")
                        .font(.subheadline.bold())
                    Text("Goal: \(goal) min")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if goal > 0 {
                ProgressView(value: clampedProgress, total: Double(goal))
                    .tint(.limeGreen)
            } else {
                Text("No goal set")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text("Current session: \(liveMinutes) min")
                .font(.caption2)
                .foregroundColor(.secondary)

            HStack(spacing: 10) {
                Button {
                    if !isRunning {
                        sessionStart = Date()
                        liveMinutes = 0
                        isRunning = true
                    }
                } label: {
                    Label("Start", systemImage: "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(isRunning ? Color.white.opacity(0.08) : Color.white.opacity(0.18))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(isRunning)

                Button {
                    stopAndCommit()
                } label: {
                    Label("Stop", systemImage: "stop.fill")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(isRunning ? Color.red.opacity(0.25) : Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(!isRunning)

                Spacer()
            }
        }
        .padding(14)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        )
        .shadow(radius: 6, y: 3)
        .onReceive(
            Timer.publish(every: 1, on: .main, in: .common).autoconnect()
        ) { date in
            if isRunning {
                updateLiveMinutes(now: date)
            }
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase != .active {
                stopAndCommit()
            }
        }
        .onDisappear {
            stopAndCommit()
        }
    }
}

// MARK: - Manual Tracker Row (no hourly limit)

struct TrackerRow: View {
    let title: String
    let unit: String
    @Binding var value: Int
    let goal: Int
    let step: Int

    private var clampedProgress: Double {
        guard goal > 0 else { return 0 }
        return min(Double(value), Double(goal))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.headline)

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(value)\(unit)")
                        .font(.subheadline.bold())
                    Text("Goal: \(goal)\(unit)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if goal > 0 {
                ProgressView(value: clampedProgress, total: Double(goal))
                    .tint(.limeGreen)
            } else {
                Text("No goal set")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            HStack(spacing: 8) {
                Button {
                    value = max(0, value - step)
                } label: {
                    Image(systemName: "minus")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                TextField("0", value: $value, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .frame(width: 70)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                Button {
                    value += step
                } label: {
                    Image(systemName: "plus")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                Spacer()
            }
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
        TrackerMenu()
    }
}
