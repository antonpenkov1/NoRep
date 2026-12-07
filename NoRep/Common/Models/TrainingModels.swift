import Foundation

// MARK: - Training log value types

/// One set: weight is always stored in kilograms, converted for display.
struct LoggedSet: Codable, Identifiable, Hashable {
    var id = UUID()
    var weightKg: Double?
    var reps: Int?
    var done = false

    var isEmpty: Bool { weightKg == nil && reps == nil }
}

struct LoggedExercise: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var sets: [LoggedSet]

    /// Heaviest completed or entered set, used for progress.
    var topSet: LoggedSet? {
        sets.filter { $0.weightKg != nil }.max { ($0.weightKg ?? 0) < ($1.weightKg ?? 0) }
    }

    /// Epley estimate of the one-rep max from the best set of the day.
    var estimatedOneRepMaxKg: Double? {
        sets.compactMap { set -> Double? in
            guard let w = set.weightKg, w > 0 else { return nil }
            let reps = max(1, set.reps ?? 1)
            return reps == 1 ? w : w * (1 + Double(reps) / 30)
        }.max()
    }
}

/// Everything the athlete wrote for one calendar day.
struct DayLog: Equatable {
    var day: Date
    var plan: String = ""
    var note: String = ""
    var rating: Int?
    var exercises: [LoggedExercise] = []
    var plannedWOD: WorkoutPlan?

    var hasLog: Bool {
        !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || exercises.contains { $0.sets.contains { !$0.isEmpty || $0.done } }
            || rating != nil
    }

    /// Exercises added ahead with empty sets are the plan for that day.
    var hasPlan: Bool {
        !plan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || plannedWOD != nil
            || !exercises.isEmpty
    }
}

// MARK: - Units

enum WeightUnit: String, Codable, CaseIterable, Identifiable {
    case kg
    case lb

    var id: String { rawValue }

    private static let poundsPerKilogram = 2.2046226218

    var symbol: String {
        switch self {
        case .kg: return String(localized: "kg", comment: "Kilograms unit")
        case .lb: return String(localized: "lb", comment: "Pounds unit")
        }
    }

    func display(_ kilograms: Double) -> Double {
        self == .kg ? kilograms : kilograms * Self.poundsPerKilogram
    }

    func kilograms(_ value: Double) -> Double {
        self == .kg ? value : value / Self.poundsPerKilogram
    }

    /// "82.5", "80", "176.4": at most one decimal, no trailing zero.
    /// Wheel step and the − / + step, in display units.
    var wheelStep: Double { self == .kg ? 0.5 : 1 }
    var buttonStep: Double { self == .kg ? 2.5 : 5 }
    var wheelMax: Double { self == .kg ? 400 : 900 }
    /// Quick jumps offered as chips.
    var jumps: [Double] { self == .kg ? [5, 10] : [10, 20] }

    func format(_ kilograms: Double) -> String {
        let value = (display(kilograms) * 10).rounded() / 10
        if value == value.rounded() {
            return String(Int(value))
        }
        return String(format: "%.1f", value)
    }

    /// Parses what the athlete typed; accepts both "82.5" and "82,5".
    func parse(_ text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(cleaned), value >= 0 else { return nil }
        return kilograms(value)
    }
}

// MARK: - Exercise library

/// Movements offered in the picker. Names stay in English, the way they are
/// written on the box whiteboard; athletes can always type their own.
enum ExerciseLibrary {

    struct Group: Identifiable {
        var id: String { title }
        let title: String
        let names: [String]
    }

    static let groups: [Group] = [
        Group(title: String(localized: "Squat"), names: [
            "Back Squat", "Front Squat", "Overhead Squat", "Box Squat", "Pause Squat", "Goblet Squat", "Bulgarian Split Squat"
        ]),
        Group(title: String(localized: "Pull"), names: [
            "Deadlift", "Sumo Deadlift", "Romanian Deadlift", "Trap Bar Deadlift", "Barbell Row", "Pendlay Row", "Good Morning", "Hip Thrust"
        ]),
        Group(title: String(localized: "Press"), names: [
            "Strict Press", "Push Press", "Push Jerk", "Split Jerk", "Bench Press", "Incline Bench Press", "Dumbbell Press"
        ]),
        Group(title: String(localized: "Olympic"), names: [
            "Snatch", "Power Snatch", "Hang Power Snatch", "Squat Snatch", "Clean", "Power Clean", "Hang Power Clean", "Squat Clean", "Clean & Jerk", "Snatch Balance"
        ]),
        Group(title: String(localized: "Gymnastics"), names: [
            "Pull-up", "Weighted Pull-up", "Chest-to-Bar", "Ring Dip", "Weighted Dip", "Handstand Push-up", "Muscle-up", "Toes-to-Bar"
        ]),
        Group(title: String(localized: "Odd objects"), names: [
            "Kettlebell Swing", "Turkish Get-up", "Farmer Carry", "Sandbag Clean", "Wall Ball", "Thruster", "Dumbbell Snatch"
        ])
    ]

    static var all: [String] { groups.flatMap(\.names) }
}

extension Calendar {
    /// Monday-first week containing the date, regardless of the device locale.
    func trainingWeek(containing date: Date) -> [Date] {
        var cal = self
        cal.firstWeekday = 2
        let start = cal.dateInterval(of: .weekOfYear, for: date)?.start ?? cal.startOfDay(for: date)
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }
}
