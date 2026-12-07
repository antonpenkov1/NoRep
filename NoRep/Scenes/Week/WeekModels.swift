import Foundation

enum WeekModels {

    enum DayStatus: Equatable {
        case empty
        case planned
        case logged
    }

    struct DayCell: Identifiable, Equatable {
        var id: Date { date }
        var date: Date
        var weekday: String
        var number: String
        var isToday: Bool
        var isSelected: Bool
        var status: DayStatus
    }

    struct SetRow: Identifiable, Equatable {
        var id: UUID
        var number: Int
        var weightText: String
        var repsText: String
        /// Last time's numbers, shown as placeholders; ✓ on an empty set accepts them.
        var ghostWeight: String
        var ghostReps: String
        var done: Bool
        // Raw values for the set editor.
        var weightKg: Double?
        var reps: Int?
        var lastTime: LoggedSet?
        var above: LoggedSet?
    }

    struct ExerciseCard: Identifiable, Equatable {
        var id: UUID
        var name: String
        var lastTimeText: String?
        var sets: [SetRow]
        var canCopyLast: Bool
    }

    struct TimerRow: Identifiable, Equatable {
        var id: UUID
        var title: String
        var detail: String
        var score: String
    }

    struct WODOption: Identifiable, Equatable {
        var id: UUID
        var name: String
    }

    struct ViewModel: Equatable {
        var weekTitle: String = ""
        var isCurrentWeek = true
        var days: [DayCell] = []
        var dayTitle: String = ""
        var plan: String = ""
        var plannedWODTitle: String?
        var plannedWODDetail: String?
        var note: String = ""
        var rating: Int?
        var exercises: [ExerciseCard] = []
        var timerResults: [TimerRow] = []
        var unitSymbol: String = ""
        var unit: WeightUnit = .kg
        var savedWODs: [WODOption] = []
    }

    struct Response {
        var week: [Date]
        var selectedDay: Date
        var logs: [Date: DayLog]
        /// Days with a finished timer workout; they count as trained.
        var timerDays: Set<Date>
        var log: DayLog
        /// Previous session of each exercise on the selected day, keyed by exercise id.
        var lastSessions: [UUID: ExerciseSession]
        var timerResults: [WorkoutResult]
        var savedWODs: [SavedWOD]
        var unit: WeightUnit
    }
}
