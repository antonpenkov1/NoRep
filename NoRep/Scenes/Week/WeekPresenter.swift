import Foundation

@MainActor
protocol WeekPresentationLogic {
    func presentLoad(_ response: WeekModels.Response)
}

@MainActor
final class WeekPresenter: WeekPresentationLogic {

    weak var display: WeekViewStore?
    private let calendar = Calendar.current

    func presentLoad(_ response: WeekModels.Response) {
        let unit = response.unit
        let today = calendar.startOfDay(for: Date())

        let days = response.week.map { date -> WeekModels.DayCell in
            let log = response.logs[date]
            let status: WeekModels.DayStatus
            if log?.hasLog == true || response.timerDays.contains(date) {
                status = .logged
            } else if log?.hasPlan == true {
                status = .planned
            } else {
                status = .empty
            }
            return WeekModels.DayCell(
                date: date,
                weekday: date.formatted(.dateTime.weekday(.narrow)),
                number: date.formatted(.dateTime.day()),
                isToday: date == today,
                isSelected: date == response.selectedDay,
                status: status
            )
        }

        let exercises = response.log.exercises.map { exercise -> WeekModels.ExerciseCard in
            let last = response.lastSessions[exercise.id]
            let lastSets = last?.exercise.sets ?? []
            let rows = exercise.sets.enumerated().map { index, set -> WeekModels.SetRow in
                let lastTime: LoggedSet? = index < lastSets.count ? lastSets[index] : nil
                let above: LoggedSet? = index > 0 ? exercise.sets[index - 1] : nil
                let ghost = lastTime ?? above
                return WeekModels.SetRow(
                    id: set.id,
                    number: index + 1,
                    weightText: set.weightKg.map(unit.format) ?? "",
                    repsText: set.reps.map(String.init) ?? "",
                    ghostWeight: ghost?.weightKg.map(unit.format) ?? "–",
                    ghostReps: ghost?.reps.map(String.init) ?? "–",
                    done: set.done,
                    weightKg: set.weightKg,
                    reps: set.reps,
                    lastTime: lastTime,
                    above: above.flatMap { $0.isEmpty ? nil : $0 }
                )
            }
            let lastText = last.map { session -> String in
                let date = session.day.formatted(.dateTime.day().month(.abbreviated))
                let sets = Self.setsSummary(session.exercise.sets, unit: unit)
                return String(localized: "Last time, \(date): \(sets)")
            }
            return WeekModels.ExerciseCard(
                id: exercise.id,
                name: exercise.name,
                lastTimeText: lastText,
                sets: rows,
                canCopyLast: last != nil && exercise.sets.allSatisfy(\.isEmpty)
            )
        }

        let timerRows = response.timerResults.map { result in
            WeekModels.TimerRow(
                id: result.id,
                title: result.title,
                detail: result.detail,
                score: Self.score(result)
            )
        }

        display?.displayLoad(WeekModels.ViewModel(
            weekTitle: Self.weekTitle(response.week),
            isCurrentWeek: response.week.contains(today),
            days: days,
            // Russian puts weekdays in lowercase; a title starts with a capital.
            dayTitle: response.selectedDay.formatted(.dateTime.weekday(.wide).day().month(.wide)).capitalizedFirst,
            plan: response.log.plan,
            plannedWODTitle: response.log.plannedWOD?.title,
            plannedWODDetail: response.log.plannedWOD?.detail,
            note: response.log.note,
            rating: response.log.rating,
            exercises: exercises,
            timerResults: timerRows,
            unitSymbol: unit.symbol,
            unit: unit,
            savedWODs: response.savedWODs.map { .init(id: $0.id, name: $0.name) }
        ))
    }

    // MARK: - Formatting

    /// Gym whiteboard notation: runs of identical sets collapse to
    /// "sets×reps @ weight", e.g. "4×5 @ 82.5, 1×3 @ 87.5".
    static func setsSummary(_ sets: [LoggedSet], unit: WeightUnit) -> String {
        let filled = sets.filter { !$0.isEmpty }
        guard !filled.isEmpty else { return "–" }
        var groups: [(set: LoggedSet, count: Int)] = []
        for set in filled {
            if let last = groups.last, last.set.weightKg == set.weightKg, last.set.reps == set.reps {
                groups[groups.count - 1].count += 1
            } else {
                groups.append((set, 1))
            }
        }
        return groups.map { group in
            let reps = group.set.reps.map { "\(group.count)×\($0)" } ?? "\(group.count)×"
            guard let weight = group.set.weightKg else { return reps }
            return "\(reps) @ \(unit.format(weight))"
        }.joined(separator: ", ")
    }

    private static func weekTitle(_ week: [Date]) -> String {
        guard let first = week.first, let last = week.last else { return "" }
        let cal = Calendar.current
        if cal.isDate(first, equalTo: last, toGranularity: .month) {
            return "\(first.formatted(.dateTime.day()))–\(last.formatted(.dateTime.day().month(.wide)))"
        }
        return "\(first.formatted(.dateTime.day().month(.abbreviated)))–\(last.formatted(.dateTime.day().month(.abbreviated)))"
    }

    private static func score(_ result: WorkoutResult) -> String {
        if let rounds = result.rounds, result.typeID != WorkoutType.forTime.rawValue {
            return String(localized: "\(rounds) rounds")
        }
        return String(format: "%d:%02d", result.totalSeconds / 60, result.totalSeconds % 60)
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
