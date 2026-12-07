import SwiftUI

@MainActor
final class WeekViewStore: ObservableObject {
    @Published var viewModel = WeekModels.ViewModel()

    var interactor: WeekBusinessLogic!

    func displayLoad(_ viewModel: WeekModels.ViewModel) {
        self.viewModel = viewModel
    }
}

enum WeekSceneFactory {
    @MainActor
    static func make(router appRouter: AppRouter) -> WeekViewStore {
        let store = WeekViewStore()
        let presenter = WeekPresenter()
        presenter.display = store
        store.interactor = WeekInteractor(presenter: presenter) { [weak appRouter] plan in
            appRouter?.push(.workout(plan))
        }
        return store
    }
}

struct WeekView: View {
    @StateObject private var store: WeekViewStore
    @ObservedObject private var router: AppRouter
    @State private var showPicker = false

    init(router: AppRouter) {
        _store = StateObject(wrappedValue: WeekSceneFactory.make(router: router))
        self.router = router
    }

    private var vm: WeekModels.ViewModel { store.viewModel }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    WeekStrip(days: vm.days) { store.interactor.selectDay($0) }
                    Text(vm.dayTitle)
                        .font(.system(.title2, design: .rounded).weight(.heavy))
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.top, 6)
                    planCard
                    notesCard
                    ForEach(vm.exercises) { exercise in
                        ExerciseCardView(
                            card: exercise,
                            unit: vm.unit,
                            interactor: store.interactor,
                            onProgress: { router.push(.exerciseProgress(exercise.name)) }
                        )
                    }
                    addExerciseButton
                    if !vm.timerResults.isEmpty {
                        timerCard
                    }
                    ratingCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { EmptyView() }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button {
                    hideKeyboard()
                } label: {
                    Image(systemName: "keyboard.chevron.compact.down")
                }
                .accessibilityLabel(Text("Hide keyboard"))
            }
        }
        .sheet(isPresented: $showPicker) {
            ExercisePickerView { names in
                store.interactor.addExercises(named: names)
            }
        }
        .onAppear { store.interactor.load() }
        .onChange(of: router.selectedTab) { _, tab in
            // Timer results and saved WODs may have changed on the other tabs.
            if tab == .week { store.interactor.load() }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            Text(vm.weekTitle)
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer()
            if !vm.isCurrentWeek {
                Button("Today") { store.interactor.goToToday() }
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .glassSurface(Capsule())
                    .buttonStyle(.plain)
            }
            circleButton("chevron.left", label: "Previous week") { store.interactor.shiftWeek(by: -1) }
            circleButton("chevron.right", label: "Next week") { store.interactor.shiftWeek(by: 1) }
        }
        .padding(.top, 12)
    }

    private func circleButton(_ icon: String, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.body.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 36, height: 36)
                .glassSurface(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }

    // MARK: - Plan & notes

    private var planCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("Plan")
                TextField(
                    "",
                    text: Binding(get: { vm.plan }, set: { store.interactor.setPlan($0) }),
                    prompt: Text("Back squat 5 × 5, then Fran").foregroundStyle(Theme.textSecondary.opacity(0.6)),
                    axis: .vertical
                )
                .font(.system(.body, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1...6)

                if let wod = vm.plannedWODTitle {
                    HStack(spacing: 10) {
                        Image(systemName: "bookmark.fill")
                            .foregroundStyle(Theme.work)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(wod)
                                .font(.system(.body, design: .rounded).weight(.bold))
                                .foregroundStyle(Theme.textPrimary)
                            if let detail = vm.plannedWODDetail {
                                Text(detail)
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                        .lineLimit(1)
                        Spacer(minLength: 4)
                        Button {
                            store.interactor.detachWOD()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(Theme.textSecondary)
                                .frame(width: 30, height: 30)
                        }
                        .accessibilityLabel(Text("Remove WOD"))
                        Button {
                            store.interactor.startPlannedWOD()
                        } label: {
                            Label("Start", systemImage: "play.fill")
                                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 14)
                                .frame(height: 36)
                                .glassSurface(Capsule(), tint: Theme.work, interactive: true, fallback: Theme.work)
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 2)
                }
                planButtons
            }
        }
    }

    /// Plan by picking, not only by writing: exercises from the list, a saved WOD.
    private var planButtons: some View {
        HStack(spacing: 18) {
            Button {
                showPicker = true
            } label: {
                Label("Pick exercises", systemImage: "checklist")
            }
            .foregroundStyle(Theme.accent)
            if vm.plannedWODTitle == nil && !vm.savedWODs.isEmpty {
                Menu {
                    ForEach(vm.savedWODs) { wod in
                        Button(wod.name) { store.interactor.attachWOD(id: wod.id) }
                    }
                } label: {
                    Label("Add a saved WOD", systemImage: "bookmark")
                }
                .foregroundStyle(Theme.work)
            }
            Spacer(minLength: 0)
        }
        .font(.system(.subheadline, design: .rounded).weight(.bold))
        .buttonStyle(.plain)
        .padding(.top, 2)
    }

    private var notesCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("Notes")
                TextField(
                    "",
                    text: Binding(get: { vm.note }, set: { store.interactor.setNote($0) }),
                    prompt: Text("Write anything: what you did, how it went").foregroundStyle(Theme.textSecondary.opacity(0.6)),
                    axis: .vertical
                )
                .font(.system(.body, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2...12)
            }
        }
    }

    // MARK: - Exercises

    private var addExerciseButton: some View {
        Button {
            showPicker = true
        } label: {
            Label("Add exercise", systemImage: "plus")
                .font(.system(.headline, design: .rounded).weight(.heavy))
                .foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .glassSurface(RoundedRectangle(cornerRadius: 16, style: .continuous), interactive: true)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Theme.accent.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Timer results & rating

    private var timerCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("From the timer")
                ForEach(vm.timerResults) { row in
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.title)
                                .font(.system(.body, design: .rounded).weight(.bold))
                                .foregroundStyle(Theme.textPrimary)
                            Text(row.detail)
                                .font(.system(.footnote, design: .rounded))
                                .foregroundStyle(Theme.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text(row.score)
                            .font(.system(.title3, design: .rounded).weight(.heavy).monospacedDigit())
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
        }
    }

    private static let feelings = ["🤕", "😮‍💨", "😐", "💪", "🔥"]

    private var ratingCard: some View {
        Card {
            HStack {
                sectionTitle("How was it?")
                Spacer()
                ForEach(Array(Self.feelings.enumerated()), id: \.offset) { index, emoji in
                    let value = index + 1
                    Button {
                        store.interactor.setRating(vm.rating == value ? nil : value)
                    } label: {
                        Text(emoji)
                            .font(.title2)
                            .opacity(vm.rating == value ? 1 : (vm.rating == nil ? 0.7 : 0.3))
                            .scaleEffect(vm.rating == value ? 1.2 : 1)
                            .frame(width: 40, height: 40)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .animation(.snappy, value: vm.rating)
    }

    private func sectionTitle(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .foregroundStyle(Theme.textSecondary)
    }
}

// MARK: - Week strip

private struct WeekStrip: View {
    let days: [WeekModels.DayCell]
    let onSelect: (Date) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(days) { day in
                Button {
                    onSelect(day.date)
                } label: {
                    VStack(spacing: 6) {
                        Text(day.weekday)
                            .font(.system(.caption, design: .rounded).weight(.semibold))
                            .foregroundStyle(day.isSelected ? Theme.textPrimary : Theme.textSecondary)
                        Text(day.number)
                            .font(.system(.title3, design: .rounded).weight(.heavy).monospacedDigit())
                            .foregroundStyle(day.isToday && !day.isSelected ? Theme.accent : Theme.textPrimary)
                        statusMark(day.status)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if day.isSelected {
                            Color.clear
                                .glassSurface(RoundedRectangle(cornerRadius: 16, style: .continuous),
                                              tint: Theme.accent.opacity(0.55),
                                              fallback: Theme.accent.opacity(0.3))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(day.date.formatted(.dateTime.weekday(.wide).day().month(.wide))))
                .accessibilityAddTraits(day.isSelected ? .isSelected : [])
            }
        }
        .animation(.snappy(duration: 0.25), value: days.first(where: \.isSelected)?.date)
    }

    @ViewBuilder
    private func statusMark(_ status: WeekModels.DayStatus) -> some View {
        switch status {
        case .logged:
            Circle().fill(Theme.work).frame(width: 6, height: 6)
        case .planned:
            Circle().strokeBorder(Theme.rest, lineWidth: 1.5).frame(width: 6, height: 6)
        case .empty:
            Color.clear.frame(width: 6, height: 6)
        }
    }
}

// MARK: - Exercise card

private struct ExerciseCardView: View {
    let card: WeekModels.ExerciseCard
    let unit: WeightUnit
    let interactor: WeekBusinessLogic
    let onProgress: () -> Void
    @State private var editing: WeekModels.SetRow?

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(card.name)
                        .font(.system(.title3, design: .rounded).weight(.heavy))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Menu {
                        Button(action: onProgress) {
                            Label("Progress", systemImage: "chart.line.uptrend.xyaxis")
                        }
                        Button(role: .destructive) {
                            interactor.removeExercise(id: card.id)
                        } label: {
                            Label("Remove exercise", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.body.weight(.bold))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(width: 32, height: 28)
                    }
                    .accessibilityLabel(Text("More"))
                }
                if let last = card.lastTimeText {
                    Text(last)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(Theme.textSecondary)
                }
                VStack(spacing: 8) {
                    ForEach(card.sets) { row in
                        SetRowView(
                            row: row,
                            unit: unit.symbol,
                            onEdit: { editing = row },
                            onToggle: { interactor.toggleDone(set: row.id, exercise: card.id) },
                            onDelete: { interactor.removeSet(row.id, from: card.id) }
                        )
                    }
                }
                .padding(.top, 2)
                HStack(spacing: 16) {
                    Button {
                        interactor.addSet(to: card.id)
                    } label: {
                        Label("Set", systemImage: "plus")
                    }
                    if card.canCopyLast {
                        Button {
                            interactor.copyLastTime(exercise: card.id)
                        } label: {
                            Label("Same as last time", systemImage: "arrow.counterclockwise")
                        }
                    }
                    Spacer()
                }
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(Theme.accent)
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
        }
        .animation(.snappy(duration: 0.25), value: card.sets.map(\.id))
        .sheet(item: $editing) { row in
            SetEditorSheet(exerciseName: card.name, row: row, unit: unit) { weight, reps, markDone in
                interactor.updateSet(row.id, exercise: card.id, weightKg: weight, reps: reps, markDone: markDone)
            }
        }
    }
}

/// The heart of the log: big chalk-style numbers, last time's values as
/// placeholders, and ✓ that accepts them when the set went as before.
/// Tapping the numbers opens the set editor.
private struct SetRowView: View {
    let row: WeekModels.SetRow
    let unit: String
    let onEdit: () -> Void
    let onToggle: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text("\(row.number)")
                .font(.system(.subheadline, design: .rounded).weight(.bold).monospacedDigit())
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 18)

            Button(action: onEdit) {
                HStack(spacing: 8) {
                    number(row.weightText, ghost: row.ghostWeight)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("weight-\(row.number)")
                    Text(unit)
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                    Text("×")
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .foregroundStyle(Theme.textSecondary)
                    number(row.repsText, ghost: row.ghostReps)
                        .frame(width: 64)
                        .accessibilityIdentifier("reps-\(row.number)")
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(row.weightText.isEmpty ? "Set \(row.number), empty" : "Set \(row.number): \(row.weightText) \(unit) × \(row.repsText)"))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("set-\(row.number)")

            Button(action: onToggle) {
                Image(systemName: row.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(row.done ? Theme.work : Theme.textSecondary.opacity(0.6))
                    .symbolEffect(.bounce, value: row.done)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(row.done ? "Set done" : "Mark set done"))
            .accessibilityIdentifier("done-\(row.number)")
        }
        .contextMenu {
            Button(role: .destructive, action: onDelete) {
                Label("Delete set", systemImage: "trash")
            }
        }
    }

    /// Entered value in white (green once done); otherwise last time's value, dimmed.
    private func number(_ text: String, ghost: String) -> some View {
        Text(text.isEmpty ? ghost : text)
            .font(.system(size: 26, weight: .heavy, design: .rounded).monospacedDigit())
            .foregroundStyle(text.isEmpty ? Theme.textSecondary.opacity(0.45) : (row.done ? Theme.work : Theme.textPrimary))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.06))
            )
    }
}

@MainActor
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
