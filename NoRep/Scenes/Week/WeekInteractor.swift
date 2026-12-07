import Foundation

@MainActor
protocol WeekBusinessLogic {
    func load()
    func selectDay(_ date: Date)
    func shiftWeek(by weeks: Int)
    func goToToday()

    func setPlan(_ text: String)
    func setNote(_ text: String)
    func setRating(_ rating: Int?)
    func attachWOD(id: UUID)
    func detachWOD()
    func startPlannedWOD()

    func addExercise(named name: String)
    func addExercises(named names: [String])
    func updateSet(_ setID: UUID, exercise exerciseID: UUID, weightKg: Double?, reps: Int?, markDone: Bool)
    func removeExercise(id: UUID)
    func addSet(to exerciseID: UUID)
    func removeSet(_ setID: UUID, from exerciseID: UUID)
    func toggleDone(set setID: UUID, exercise exerciseID: UUID)
    func copyLastTime(exercise exerciseID: UUID)
}

@MainActor
final class WeekInteractor: WeekBusinessLogic {

    private let presenter: WeekPresentationLogic
    private let store: TrainingStore
    private let history: HistoryStore
    private let wods: WODStore
    private let defaults: SetupDefaultsStore
    private let startWorkout: (WorkoutPlan) -> Void
    private let calendar = Calendar.current

    private var selectedDay: Date
    private var log: DayLog
    private var savedWODs: [SavedWOD] = []

    init(presenter: WeekPresentationLogic,
         store: TrainingStore = .shared,
         history: HistoryStore = .shared,
         wods: WODStore = .shared,
         defaults: SetupDefaultsStore = .shared,
         startWorkout: @escaping (WorkoutPlan) -> Void) {
        self.presenter = presenter
        self.store = store
        self.history = history
        self.wods = wods
        self.defaults = defaults
        self.startWorkout = startWorkout
        selectedDay = Calendar.current.startOfDay(for: Date())
        log = DayLog(day: selectedDay)
    }

    // MARK: - Navigation

    func load() {
        log = store.log(for: selectedDay)
        savedWODs = wods.load()
        present()
    }

    func selectDay(_ date: Date) {
        selectedDay = calendar.startOfDay(for: date)
        load()
    }

    func shiftWeek(by weeks: Int) {
        guard let date = calendar.date(byAdding: .day, value: 7 * weeks, to: selectedDay) else { return }
        selectDay(date)
    }

    func goToToday() {
        selectDay(Date())
    }

    // MARK: - Day fields

    func setPlan(_ text: String) {
        guard text != log.plan else { return }
        log.plan = text
        commit()
    }

    func setNote(_ text: String) {
        guard text != log.note else { return }
        log.note = text
        commit()
    }

    func setRating(_ rating: Int?) {
        log.rating = rating
        commit()
    }

    func attachWOD(id: UUID) {
        guard let wod = savedWODs.first(where: { $0.id == id }) else { return }
        log.plannedWOD = wod.plan
        commit()
    }

    func detachWOD() {
        log.plannedWOD = nil
        commit()
    }

    func startPlannedWOD() {
        guard let plan = log.plannedWOD else { return }
        startWorkout(plan)
    }

    // MARK: - Exercises

    func addExercise(named name: String) {
        addExercises(named: [name])
    }

    func addExercises(named names: [String]) {
        for name in names {
            // Start with as many empty sets as last time, so the ghosts line up.
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let lastCount = store.sessions(named: trimmed, before: selectedDay).first?.exercise.sets.count ?? 0
            log.exercises.append(LoggedExercise(name: trimmed, sets: (0..<max(1, lastCount)).map { _ in LoggedSet() }))
        }
        commit()
    }

    func updateSet(_ setID: UUID, exercise exerciseID: UUID, weightKg: Double?, reps: Int?, markDone: Bool) {
        mutateSet(setID, in: exerciseID) { set in
            set.weightKg = weightKg
            set.reps = reps
            if markDone { set.done = true }
        }
    }

    func removeExercise(id: UUID) {
        log.exercises.removeAll { $0.id == id }
        commit()
    }

    func addSet(to exerciseID: UUID) {
        mutateExercise(exerciseID) { $0.sets.append(LoggedSet()) }
    }

    func removeSet(_ setID: UUID, from exerciseID: UUID) {
        mutateExercise(exerciseID) { $0.sets.removeAll { $0.id == setID } }
    }

    /// Checking an empty set means "did what the placeholder says".
    func toggleDone(set setID: UUID, exercise exerciseID: UUID) {
        guard let exIndex = log.exercises.firstIndex(where: { $0.id == exerciseID }),
              let setIndex = log.exercises[exIndex].sets.firstIndex(where: { $0.id == setID }) else { return }
        var set = log.exercises[exIndex].sets[setIndex]
        if !set.done, let ghost = ghost(forSetAt: setIndex, in: log.exercises[exIndex]) {
            if set.weightKg == nil { set.weightKg = ghost.weightKg }
            if set.reps == nil { set.reps = ghost.reps }
        }
        set.done.toggle()
        log.exercises[exIndex].sets[setIndex] = set
        commit()
    }

    func copyLastTime(exercise exerciseID: UUID) {
        guard let exercise = log.exercises.first(where: { $0.id == exerciseID }),
              let last = store.sessions(named: exercise.name, before: selectedDay).first else { return }
        mutateExercise(exerciseID) { current in
            current.sets = last.exercise.sets.map { LoggedSet(weightKg: $0.weightKg, reps: $0.reps) }
        }
    }

    // MARK: - Internals

    /// What to suggest for a set: the same set last time, else the set above it today.
    private func ghost(forSetAt index: Int, in exercise: LoggedExercise) -> LoggedSet? {
        if let last = store.sessions(named: exercise.name, before: selectedDay).first?.exercise.sets,
           index < last.count {
            return last[index]
        }
        return index > 0 ? exercise.sets[index - 1] : nil
    }

    private func mutateExercise(_ id: UUID, _ change: (inout LoggedExercise) -> Void) {
        guard let index = log.exercises.firstIndex(where: { $0.id == id }) else { return }
        change(&log.exercises[index])
        commit()
    }

    private func mutateSet(_ setID: UUID, in exerciseID: UUID, _ change: (inout LoggedSet) -> Void) {
        mutateExercise(exerciseID) { exercise in
            guard let index = exercise.sets.firstIndex(where: { $0.id == setID }) else { return }
            change(&exercise.sets[index])
        }
    }

    private func commit() {
        store.save(log)
        present()
    }

    private func present() {
        let week = calendar.trainingWeek(containing: selectedDay)
        var logs = store.logs(for: week)
        logs[selectedDay] = log
        var lastSessions: [UUID: ExerciseSession] = [:]
        for exercise in log.exercises {
            lastSessions[exercise.id] = store.sessions(named: exercise.name, before: selectedDay).first
        }
        let results = history.load()
        let dayResults = results.filter { calendar.isDate($0.date, inSameDayAs: selectedDay) }
        let timerDays = Set(results.map { calendar.startOfDay(for: $0.date) })
        presenter.presentLoad(.init(
            week: week,
            selectedDay: selectedDay,
            logs: logs,
            timerDays: timerDays,
            log: log,
            lastSessions: lastSessions,
            timerResults: dayResults,
            savedWODs: savedWODs,
            unit: defaults.weightUnit
        ))
    }
}
