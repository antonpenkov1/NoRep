import Foundation

@MainActor
protocol LiftsBusinessLogic {
    func load()
}

@MainActor
final class LiftsInteractor: LiftsBusinessLogic {

    private let presenter: LiftsPresentationLogic
    private let store: TrainingStore
    private let history: HistoryStore
    private let defaults: SetupDefaultsStore

    init(presenter: LiftsPresentationLogic,
         store: TrainingStore = .shared,
         history: HistoryStore = .shared,
         defaults: SetupDefaultsStore = .shared) {
        self.presenter = presenter
        self.store = store
        self.history = history
        self.defaults = defaults
    }

    func load() {
        let lifts = store.loggedExerciseNames().map { name in
            (name: name, sessions: store.sessions(named: name))
        }
        presenter.presentLoad(.init(
            workoutCount: history.load().count,
            lifts: lifts,
            unit: defaults.weightUnit
        ))
    }
}

@MainActor
protocol ExerciseProgressBusinessLogic {
    func load()
}

@MainActor
final class ExerciseProgressInteractor: ExerciseProgressBusinessLogic {

    private let name: String
    private let presenter: ExerciseProgressPresentationLogic
    private let store: TrainingStore
    private let defaults: SetupDefaultsStore

    init(name: String,
         presenter: ExerciseProgressPresentationLogic,
         store: TrainingStore = .shared,
         defaults: SetupDefaultsStore = .shared) {
        self.name = name
        self.presenter = presenter
        self.store = store
        self.defaults = defaults
    }

    func load() {
        presenter.present(sessions: store.sessions(named: name), unit: defaults.weightUnit)
    }
}
