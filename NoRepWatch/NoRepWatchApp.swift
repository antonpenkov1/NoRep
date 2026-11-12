import SwiftUI

@main
struct NoRepWatchApp: App {

    init() {
        WatchSync.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                if let demo = demoWorkout {
                    WatchWorkoutView(plan: WorkoutPlan(type: demo.type, blocks: [MixBlock(block: demo.block)], countdown: 0))
                } else if let config = demoConfig {
                    WatchConfigView(config: config)
                } else {
                    WatchHomeView()
                }
            }
        }
    }

    /// Screenshot automation: `simctl launch ... -DemoWorkout emom|amrap|tabata`
    /// or `-DemoConfig emom|tabata`. Debug only.
    private var demoWorkout: (type: WorkoutType, block: WorkoutBlock)? {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "DemoWorkout") {
        case "emom", "1": return (.emom, .emom(EmomConfig(rounds: 10, interval: 60)))
        case "amrap": return (.amrap, .amrap(AmrapConfig(duration: 12 * 60)))
        case "tabata": return (.tabata, .tabata(TabataConfig()))
        default: return nil
        }
        #else
        return nil
        #endif
    }

    private var demoConfig: WatchConfig? {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "DemoConfig") {
        case "emom": return WatchConfig(type: .emom)
        case "tabata": return WatchConfig(type: .tabata)
        default: return nil
        }
        #else
        return nil
        #endif
    }
}
