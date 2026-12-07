import SwiftUI

@main
struct NoRepApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var router = AppRouter()

    init() {
        PhoneWatchSync.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            TabView(selection: $router.selectedTab) {
                NavigationStack(path: $router.timersPath) {
                    HomeView(router: router)
                        .navigationDestination(for: Route.self) { route in
                            router.destination(for: route)
                        }
                }
                .tabItem { Label("Timers", systemImage: "timer") }
                .tag(AppTab.timers)

                NavigationStack(path: $router.weekPath) {
                    WeekView(router: router)
                        .navigationDestination(for: Route.self) { route in
                            router.destination(for: route)
                        }
                }
                .tabItem { Label("Week", systemImage: "calendar") }
                .tag(AppTab.week)

                NavigationStack(path: $router.progressPath) {
                    LiftsView(router: router)
                        .navigationDestination(for: Route.self) { route in
                            router.destination(for: route)
                        }
                }
                .tabItem { Label("Progress", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(AppTab.progress)
            }
            .preferredColorScheme(.dark)
            .tint(Theme.accent)
            .onAppear { handleDemoRoute() }
        }
    }

    /// Screenshot automation: `simctl launch ... -DemoRoute <name>` opens a scene
    /// with demo data. Compiled out of release builds.
    private func handleDemoRoute() {
        #if DEBUG
        guard let demo = UserDefaults.standard.string(forKey: "DemoRoute") else { return }
        let defaults = SetupDefaultsStore.shared
        let route: Route?
        switch demo {
        case "setup-tabata":
            route = .setup(.tabata)
        case "settings":
            route = .settings
        case "benchmarks":
            route = .benchmarks
        case "mywods":
            route = .myWODs
        case "workout-emom":
            route = .workout(WorkoutPlan(
                type: .emom,
                blocks: [MixBlock(block: .emom(EmomConfig(rounds: 10, interval: 60)), note: "12 wall balls + 8 burpees")],
                countdown: 0
            ))
        case "workout-tabata":
            route = .workout(WorkoutPlan(
                type: .tabata,
                blocks: [MixBlock(block: .tabata(TabataConfig()), note: "Air squats — all out")],
                countdown: 0
            ))
        case "workout-sprint":
            // Finishes in seconds; seeded prior attempt makes the PR banner show.
            HistoryStore.shared.add(WorkoutResult(
                date: Date().addingTimeInterval(-5 * 86400),
                title: "Sprint",
                detail: "FOR TIME cap 0:10",
                totalSeconds: 25,
                typeID: WorkoutType.forTime.rawValue
            ))
            route = .workout(WorkoutPlan(
                type: .forTime,
                blocks: [MixBlock(block: .forTime(ForTimeConfig(isCapEnabled: true, timeCap: 8)), note: "400m run")],
                countdown: 0,
                customName: "Sprint"
            ))
        case "mix":
            defaults.mixBlocks = [
                MixBlock(block: .amrap(AmrapConfig(duration: 600)), note: "10 power cleans + 10 T2B"),
                MixBlock(block: .rest(120)),
                MixBlock(block: .emom(EmomConfig(rounds: 8, interval: 60)), note: "12/10 cal row"),
                MixBlock(block: .tabata(TabataConfig()), note: "Air squats")
            ]
            defaults.mixName = "Engine Day"
            route = .mixBuilder
        case "history":
            let history = HistoryStore.shared
            history.clear()
            history.add(WorkoutResult(date: Date().addingTimeInterval(-3 * 86400), title: "Tabata", detail: "TABATA 8 × 20s / 10s", totalSeconds: 230, rounds: nil))
            history.add(WorkoutResult(date: Date().addingTimeInterval(-2 * 86400), title: "Mix", detail: "AMRAP 10:00 · REST 2:00 · EMOM 8 × 1:00", totalSeconds: 1200, rounds: 14))
            history.add(WorkoutResult(date: Date().addingTimeInterval(-86400), title: "For Time", detail: "FOR TIME cap 12:00", totalSeconds: 583, rounds: 5))
            history.add(WorkoutResult(date: Date().addingTimeInterval(-3600), title: "AMRAP", detail: "AMRAP 12:00", totalSeconds: 720, rounds: 11))
            route = .history
        case "week":
            seedTrainingDemo()
            router.selectedTab = .week
            route = nil
        case "progress":
            seedTrainingDemo()
            router.selectedTab = .progress
            route = nil
        case "exercise":
            seedTrainingDemo()
            router.selectedTab = .progress
            route = .exerciseProgress("Back Squat")
        default:
            route = nil
        }
        if let route {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                router.push(route)
            }
        }
        #endif
    }

    #if DEBUG
    /// Five weeks of steadily heavier squats plus today's half-done session.
    private func seedTrainingDemo() {
        let store = TrainingStore.shared
        store.clear()
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        func day(_ offset: Int) -> Date { cal.date(byAdding: .day, value: offset, to: today)! }
        func sets(_ weight: Double, _ reps: Int, _ count: Int) -> [LoggedSet] {
            (0..<count).map { _ in LoggedSet(weightKg: weight, reps: reps, done: true) }
        }
        let squats: [Double] = [75, 77.5, 80, 80, 82.5]
        for (week, weight) in squats.enumerated() {
            let offset = -7 * (squats.count - week) + 2
            var log = DayLog(day: day(offset))
            log.exercises = [
                LoggedExercise(name: "Back Squat", sets: sets(weight, 5, 4) + [LoggedSet(weightKg: weight + 5, reps: 3, done: true)]),
                LoggedExercise(name: "Strict Press", sets: sets(40 + Double(week) * 1.25, 5, 3))
            ]
            log.note = week == 3 ? "Slept badly, kept the weight" : ""
            log.rating = [3, 4, 4, 2, 5][week]
            store.save(log)

            var pull = DayLog(day: day(offset + 2))
            pull.exercises = [LoggedExercise(name: "Deadlift", sets: sets(110 + Double(week) * 5, 3, 3))]
            pull.rating = 4
            store.save(pull)
        }
        var todayLog = DayLog(day: today)
        todayLog.plan = "Back squat 5 × 5 at 85, then Fran"
        todayLog.note = "Felt strong on the warm-up"
        todayLog.exercises = [LoggedExercise(name: "Back Squat", sets: [
            LoggedSet(weightKg: 85, reps: 5, done: true),
            LoggedSet(weightKg: 85, reps: 5, done: true),
            LoggedSet(), LoggedSet(), LoggedSet()
        ])]
        todayLog.plannedWOD = WorkoutPlan(
            type: .forTime,
            blocks: [MixBlock(block: .forTime(ForTimeConfig(isCapEnabled: true, timeCap: 600)), note: "21-15-9 thrusters 43 kg, pull-ups")],
            countdown: 10,
            customName: "Fran"
        )
        store.save(todayLog)
        var tomorrow = DayLog(day: day(1))
        tomorrow.plan = "Deadlift 3 × 3, row intervals"
        store.save(tomorrow)
    }
    #endif
}
