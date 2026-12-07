import Foundation

/// Remembers the athlete's last-used settings for every timer type
/// plus global preferences (countdown length, sound on/off).
final class SetupDefaultsStore {

    static let shared = SetupDefaultsStore()

    private struct Stored: Codable {
        var emom = EmomConfig()
        var amrap = AmrapConfig()
        var forTime = ForTimeConfig()
        var tabata = TabataConfig()
        var mixBlocks: [MixBlock] = []
        var mixName: String? = nil
        var countdown: TimeInterval = 10
        var soundEnabled = true
        var soundPack: String? = nil
        var lastPlan: WorkoutPlan? = nil
        var voiceEnabled: Bool? = nil
        var halfwayEnabled: Bool? = nil
        var healthEnabled: Bool? = nil
        var weightUnit: WeightUnit? = nil
    }

    private let key = "norep.setup.v1"
    private let defaults: UserDefaults
    private var stored: Stored

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode(Stored.self, from: data) {
            stored = decoded
        } else {
            stored = Stored()
        }
    }

    var emom: EmomConfig {
        get { stored.emom }
        set { stored.emom = newValue; persist() }
    }

    var amrap: AmrapConfig {
        get { stored.amrap }
        set { stored.amrap = newValue; persist() }
    }

    var forTime: ForTimeConfig {
        get { stored.forTime }
        set { stored.forTime = newValue; persist() }
    }

    var tabata: TabataConfig {
        get { stored.tabata }
        set { stored.tabata = newValue; persist() }
    }

    var mixBlocks: [MixBlock] {
        get { stored.mixBlocks }
        set { stored.mixBlocks = newValue; persist() }
    }

    var mixName: String {
        get { stored.mixName ?? "" }
        set { stored.mixName = newValue; persist() }
    }

    var countdown: TimeInterval {
        get { stored.countdown }
        set { stored.countdown = newValue; persist() }
    }

    var soundEnabled: Bool {
        get { stored.soundEnabled }
        set { stored.soundEnabled = newValue; persist() }
    }

    var soundPack: String {
        get { stored.soundPack ?? "classic" }
        set { stored.soundPack = newValue; persist() }
    }

    var lastPlan: WorkoutPlan? {
        get { stored.lastPlan }
        set { stored.lastPlan = newValue; persist() }
    }

    var voiceEnabled: Bool {
        get { stored.voiceEnabled ?? false }
        set { stored.voiceEnabled = newValue; persist() }
    }

    var halfwayEnabled: Bool {
        get { stored.halfwayEnabled ?? true }
        set { stored.halfwayEnabled = newValue; persist() }
    }

    var healthEnabled: Bool {
        get { stored.healthEnabled ?? false }
        set { stored.healthEnabled = newValue; persist() }
    }

    /// Defaults to pounds where the locale measures in US units.
    var weightUnit: WeightUnit {
        get { stored.weightUnit ?? (Locale.current.measurementSystem == .us ? .lb : .kg) }
        set { stored.weightUnit = newValue; persist() }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(stored) {
            defaults.set(data, forKey: key)
        }
    }
}
