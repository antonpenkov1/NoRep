import SwiftUI
import Charts

@MainActor
final class ExerciseProgressViewStore: ObservableObject {
    @Published var viewModel = ExerciseProgressModels.ViewModel()

    var interactor: ExerciseProgressBusinessLogic!

    func displayLoad(_ viewModel: ExerciseProgressModels.ViewModel) {
        self.viewModel = viewModel
    }
}

enum ExerciseProgressSceneFactory {
    @MainActor
    static func make(name: String) -> ExerciseProgressViewStore {
        let store = ExerciseProgressViewStore()
        let presenter = ExerciseProgressPresenter()
        presenter.display = store
        store.interactor = ExerciseProgressInteractor(name: name, presenter: presenter)
        return store
    }
}

struct ExerciseProgressView: View {
    let name: String
    @StateObject private var store: ExerciseProgressViewStore

    init(name: String) {
        self.name = name
        _store = StateObject(wrappedValue: ExerciseProgressSceneFactory.make(name: name))
    }

    private var vm: ExerciseProgressModels.ViewModel { store.viewModel }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    numbers
                    if vm.points.count > 1 {
                        chartCard
                    }
                    sessionsCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.large)
        .onAppear { store.interactor.load() }
    }

    /// The best set is the one number that matters here, so it gets the size.
    private var numbers: some View {
        HStack(alignment: .bottom, spacing: 18) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Best set")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(Theme.textSecondary)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(vm.bestText)
                        .font(.system(size: 64, weight: .black, design: .rounded).monospacedDigit())
                        .foregroundStyle(Theme.prepare)
                    Text(vm.unitSymbol)
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .foregroundStyle(Theme.prepare.opacity(0.7))
                }
                Text(vm.bestDetail)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("Est. 1RM")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(Theme.textSecondary)
                Text("\(vm.estimatedMaxText) \(vm.unitSymbol)")
                    .font(.system(.title2, design: .rounded).weight(.heavy).monospacedDigit())
                    .foregroundStyle(Theme.textPrimary)
                Text(vm.sessionsText)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(.top, 4)
    }

    private var chartCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 14) {
                    legend(color: Theme.work, text: "Top set", dashed: false)
                    legend(color: Theme.textSecondary, text: "Est. 1RM", dashed: true)
                }
                Chart {
                    ForEach(vm.points) { point in
                        if let max = point.estimatedMax {
                            LineMark(x: .value("Date", point.date), y: .value("Weight", max), series: .value("Line", "1RM"))
                                .interpolationMethod(.monotone)
                                .foregroundStyle(Theme.textSecondary)
                                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                        }
                    }
                    ForEach(vm.points) { point in
                        LineMark(x: .value("Date", point.date), y: .value("Weight", point.topSet), series: .value("Line", "Top"))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(Theme.work)
                            .lineStyle(StrokeStyle(lineWidth: 3))
                        PointMark(x: .value("Date", point.date), y: .value("Weight", point.topSet))
                            .foregroundStyle(Theme.work)
                    }
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisGridLine().foregroundStyle(Theme.cardBorder)
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                    }
                }
                .frame(height: 200)
            }
        }
    }

    private func legend(color: Color, text: LocalizedStringKey, dashed: Bool) -> some View {
        HStack(spacing: 6) {
            Capsule()
                .stroke(color, style: StrokeStyle(lineWidth: 2.5, dash: dashed ? [3, 3] : []))
                .frame(width: 16, height: 2)
            Text(text)
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private var sessionsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(vm.sessions) { row in
                    HStack(alignment: .firstTextBaseline) {
                        Text(row.dateText)
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(width: 96, alignment: .leading)
                        Text(row.setsText)
                            .font(.system(.body, design: .rounded).weight(.bold).monospacedDigit())
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        if row.isBest {
                            Image(systemName: "trophy.fill")
                                .foregroundStyle(Theme.prepare)
                                .accessibilityLabel(Text("Best"))
                        }
                    }
                    .padding(.vertical, 10)
                    if row.id != vm.sessions.last?.id {
                        Divider().overlay(Theme.cardBorder)
                    }
                }
            }
        }
    }
}
