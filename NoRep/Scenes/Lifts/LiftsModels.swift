import Foundation

enum LiftsModels {

    struct Row: Identifiable, Equatable {
        var id: String { name }
        var name: String
        var lastText: String
        var bestText: String
        /// Top set per session, oldest first, in display units.
        var trend: [Double]
    }

    struct ViewModel: Equatable {
        var journalSubtitle: String = ""
        var rows: [Row] = []
    }

    struct Response {
        var workoutCount: Int
        var lifts: [(name: String, sessions: [ExerciseSession])]
        var unit: WeightUnit
    }
}

enum ExerciseProgressModels {

    struct Point: Identifiable, Equatable {
        var id: Date { date }
        var date: Date
        var topSet: Double
        var estimatedMax: Double?
    }

    struct SessionRow: Identifiable, Equatable {
        var id: Date { date }
        var date: Date
        var dateText: String
        var setsText: String
        var isBest: Bool
    }

    struct ViewModel: Equatable {
        var unitSymbol: String = ""
        var bestText: String = "–"
        var bestDetail: String = ""
        var estimatedMaxText: String = "–"
        var sessionsText: String = ""
        var points: [Point] = []
        var sessions: [SessionRow] = []
    }
}
