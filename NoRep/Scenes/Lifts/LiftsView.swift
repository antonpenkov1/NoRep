import SwiftUI
import Charts

@MainActor
final class LiftsViewStore: ObservableObject {
    @Published var viewModel = LiftsModels.ViewModel()

    var interactor: LiftsBusinessLogic!

    func displayLoad(_ viewModel: LiftsModels.ViewModel) {
        self.viewModel = viewModel
    }
}

enum LiftsSceneFactory {
    @MainActor
    static func make() -> LiftsViewStore {
        let store = LiftsViewStore()
        let presenter = LiftsPresenter()
        presenter.display = store
        store.interactor = LiftsInteractor(presenter: presenter)
        return store
    }
}

/// Progress tab: the timer journal plus every lift the athlete has logged.
struct LiftsView: View {
    @StateObject private var store = LiftsSceneFactory.make()
    @ObservedObject private var router: AppRouter

    init(router: AppRouter) {
        self.router = router
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Progress")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.top, 12)
                    journalCard
                    Text("Weights")
                        .font(.system(.title3, design: .rounded).weight(.heavy))
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.top, 10)
                    if store.viewModel.rows.isEmpty {
                        emptyLifts
                    } else {
                        ForEach(store.viewModel.rows) { row in
                            Button {
                                router.push(.exerciseProgress(row.name))
                            } label: {
                                LiftRowView(row: row)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .principal) { EmptyView() } }
        .onAppear { store.interactor.load() }
        .onChange(of: router.selectedTab) { _, tab in
            if tab == .progress { store.interactor.load() }
        }
    }

    private var journalCard: some View {
        Button {
            router.push(.history)
        } label: {
            Card {
                HStack(spacing: 14) {
                    Image(systemName: "flame.fill")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 44, height: 44)
                        .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Journal")
                            .font(.system(.title3, design: .rounded).weight(.heavy))
                            .foregroundStyle(Theme.textPrimary)
                        Text(store.viewModel.journalSubtitle)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var emptyLifts: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Log a lift in Week and its progress shows up here.")
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
                Button {
                    router.selectedTab = .week
                } label: {
                    Label("Open Week", systemImage: "calendar")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct LiftRowView: View {
    let row: LiftsModels.Row

    var body: some View {
        Card {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.name)
                        .font(.system(.headline, design: .rounded).weight(.heavy))
                        .foregroundStyle(Theme.textPrimary)
                    Text(row.lastText)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                if row.trend.count > 1 {
                    Chart(Array(row.trend.enumerated()), id: \.offset) { index, value in
                        LineMark(x: .value("Session", index), y: .value("Weight", value))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(Theme.work)
                    }
                    .chartXAxis(.hidden)
                    .chartYAxis(.hidden)
                    .chartYScale(domain: (row.trend.min() ?? 0) * 0.95 ... (row.trend.max() ?? 1) * 1.02)
                    .frame(width: 64, height: 30)
                    .accessibilityHidden(true)
                }
                Text(row.bestText)
                    .font(.system(.headline, design: .rounded).weight(.heavy).monospacedDigit())
                    .foregroundStyle(Theme.prepare)
                    .lineLimit(1)
                    .fixedSize()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }
}
