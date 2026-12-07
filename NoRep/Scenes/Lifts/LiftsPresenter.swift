import Foundation

@MainActor
protocol LiftsPresentationLogic {
    func presentLoad(_ response: LiftsModels.Response)
}

@MainActor
final class LiftsPresenter: LiftsPresentationLogic {

    weak var display: LiftsViewStore?

    func presentLoad(_ response: LiftsModels.Response) {
        let unit = response.unit
        let rows = response.lifts.compactMap { lift -> LiftsModels.Row? in
            guard let latest = lift.sessions.first else { return nil }
            let date = latest.day.formatted(.dateTime.day().month(.abbreviated))
            let tops = lift.sessions.compactMap { $0.exercise.topSet?.weightKg }
            let best = tops.max()
            return LiftsModels.Row(
                name: lift.name,
                lastText: "\(date): \(WeekPresenter.setsSummary(latest.exercise.sets, unit: unit))",
                bestText: best.map { "\(unit.format($0)) \(unit.symbol)" } ?? "",
                trend: lift.sessions.reversed().compactMap { $0.exercise.topSet?.weightKg }.map(unit.display)
            )
        }
        display?.displayLoad(LiftsModels.ViewModel(
            journalSubtitle: String(localized: "Timer workouts: \(response.workoutCount)"),
            rows: rows
        ))
    }
}

@MainActor
protocol ExerciseProgressPresentationLogic {
    func present(sessions: [ExerciseSession], unit: WeightUnit)
}

@MainActor
final class ExerciseProgressPresenter: ExerciseProgressPresentationLogic {

    weak var display: ExerciseProgressViewStore?

    func present(sessions: [ExerciseSession], unit: WeightUnit) {
        let points = sessions.reversed().compactMap { session -> ExerciseProgressModels.Point? in
            guard let top = session.exercise.topSet?.weightKg else { return nil }
            return .init(
                date: session.day,
                topSet: unit.display(top),
                estimatedMax: session.exercise.estimatedOneRepMaxKg.map(unit.display)
            )
        }
        let bestSession = sessions.max { ($0.exercise.topSet?.weightKg ?? 0) < ($1.exercise.topSet?.weightKg ?? 0) }
        let bestSet = bestSession?.exercise.topSet
        let bestMax = sessions.compactMap(\.exercise.estimatedOneRepMaxKg).max()

        var bestDetail = ""
        if let bestSession, let bestSet {
            let date = bestSession.day.formatted(.dateTime.day().month(.abbreviated).year())
            bestDetail = bestSet.reps.map { String(localized: "× \($0), \(date)") } ?? date
        }

        display?.displayLoad(ExerciseProgressModels.ViewModel(
            unitSymbol: unit.symbol,
            bestText: bestSet?.weightKg.map(unit.format) ?? "–",
            bestDetail: bestDetail,
            estimatedMaxText: bestMax.map(unit.format) ?? "–",
            sessionsText: String(localized: "Sessions: \(sessions.count)"),
            points: points,
            sessions: sessions.map { session in
                .init(
                    date: session.day,
                    dateText: session.day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)),
                    setsText: WeekPresenter.setsSummary(session.exercise.sets, unit: unit),
                    isBest: session.day == bestSession?.day
                )
            }
        ))
    }
}
