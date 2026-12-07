import Foundation
import SwiftData

/// SwiftData row for one training day. Exercises and the planned WOD are
/// stored as JSON: one record per day keeps CloudKit sync simple.
/// CloudKit rules: no unique constraints, every property optional or defaulted.
@Model
final class TrainingDay {
    var id: UUID = UUID()
    var day: Date = Date()
    var plan: String = ""
    var note: String = ""
    var rating: Int?
    var exercisesData: Data = Data()
    var plannedWODData: Data?
    var updatedAt: Date = Date()

    init(day: Date) {
        id = UUID()
        self.day = day
        updatedAt = Date()
    }

    var log: DayLog {
        DayLog(
            day: day,
            plan: plan,
            note: note,
            rating: rating,
            exercises: (try? JSONDecoder().decode([LoggedExercise].self, from: exercisesData)) ?? [],
            plannedWOD: plannedWODData.flatMap { try? JSONDecoder().decode(WorkoutPlan.self, from: $0) }
        )
    }

    func apply(_ log: DayLog) {
        plan = log.plan
        note = log.note
        rating = log.rating
        exercisesData = (try? JSONEncoder().encode(log.exercises)) ?? Data()
        plannedWODData = log.plannedWOD.flatMap { try? JSONEncoder().encode($0) }
        updatedAt = Date()
    }
}

/// One day of an exercise's history, newest first in queries.
struct ExerciseSession: Equatable {
    var day: Date
    var exercise: LoggedExercise
}

@MainActor
final class TrainingStore {

    static let shared = TrainingStore()

    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    private let calendar = Calendar.current

    init(container: ModelContainer? = nil) {
        self.container = container ?? Persistence.container
    }

    func log(for date: Date) -> DayLog {
        let day = calendar.startOfDay(for: date)
        return fetch(day: day)?.log ?? DayLog(day: day)
    }

    func logs(for days: [Date]) -> [Date: DayLog] {
        guard let first = days.first, let last = days.last else { return [:] }
        let start = calendar.startOfDay(for: first)
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: last)) ?? last
        let descriptor = FetchDescriptor<TrainingDay>(predicate: #Predicate { $0.day >= start && $0.day < end })
        var result: [Date: DayLog] = [:]
        for row in (try? context.fetch(descriptor)) ?? [] {
            result[calendar.startOfDay(for: row.day)] = row.log
        }
        return result
    }

    func save(_ log: DayLog) {
        let day = calendar.startOfDay(for: log.day)
        if let row = fetch(day: day) {
            row.apply(log)
        } else {
            let row = TrainingDay(day: day)
            row.apply(log)
            context.insert(row)
        }
        try? context.save()
    }

    /// Every logged day of an exercise (matched case-insensitively), newest first.
    func sessions(named name: String, before date: Date? = nil) -> [ExerciseSession] {
        let key = Self.key(name)
        var descriptor = FetchDescriptor<TrainingDay>(sortBy: [SortDescriptor(\.day, order: .reverse)])
        if let date {
            let cutoff = calendar.startOfDay(for: date)
            descriptor.predicate = #Predicate { $0.day < cutoff }
        }
        let rows = (try? context.fetch(descriptor)) ?? []
        return rows.compactMap { row in
            guard let exercise = row.log.exercises.first(where: {
                Self.key($0.name) == key && $0.sets.contains { !$0.isEmpty }
            }) else { return nil }
            return ExerciseSession(day: row.day, exercise: exercise)
        }
    }

    /// Exercise names the athlete has logged, most recent first.
    func loggedExerciseNames() -> [String] {
        let descriptor = FetchDescriptor<TrainingDay>(sortBy: [SortDescriptor(\.day, order: .reverse)])
        var seen = Set<String>()
        var names: [String] = []
        for row in (try? context.fetch(descriptor)) ?? [] {
            for exercise in row.log.exercises where exercise.sets.contains(where: { !$0.isEmpty }) {
                if seen.insert(Self.key(exercise.name)).inserted {
                    names.append(exercise.name)
                }
            }
        }
        return names
    }

    func clear() {
        try? context.delete(model: TrainingDay.self)
        try? context.save()
    }

    static func key(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// iCloud can deliver a second row for the same day; the newest edit wins.
    private func fetch(day: Date) -> TrainingDay? {
        let end = calendar.date(byAdding: .day, value: 1, to: day) ?? day
        let descriptor = FetchDescriptor<TrainingDay>(
            predicate: #Predicate { $0.day >= day && $0.day < end },
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        return try? context.fetch(descriptor).first
    }
}
