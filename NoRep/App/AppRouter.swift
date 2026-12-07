import SwiftUI

enum Route: Hashable {
    case setup(WorkoutType)
    case mixBuilder
    case workout(WorkoutPlan)
    case history
    case settings
    case benchmarks
    case myWODs
    case exerciseProgress(String)
}

enum AppTab: Hashable {
    case timers
    case week
    case progress
}

/// Owns the tab selection and one navigation stack per tab. Scene routers push
/// routes through it, keeping navigation concerns out of interactors and presenters.
/// push/pop act on the stack of the selected tab.
@MainActor
final class AppRouter: ObservableObject {
    @Published var selectedTab: AppTab = .timers
    @Published var timersPath = NavigationPath()
    @Published var weekPath = NavigationPath()
    @Published var progressPath = NavigationPath()

    func push(_ route: Route) {
        switch selectedTab {
        case .timers: timersPath.append(route)
        case .week: weekPath.append(route)
        case .progress: progressPath.append(route)
        }
    }

    func pop() {
        switch selectedTab {
        case .timers: if !timersPath.isEmpty { timersPath.removeLast() }
        case .week: if !weekPath.isEmpty { weekPath.removeLast() }
        case .progress: if !progressPath.isEmpty { progressPath.removeLast() }
        }
    }

    func popToRoot() {
        switch selectedTab {
        case .timers: timersPath = NavigationPath()
        case .week: weekPath = NavigationPath()
        case .progress: progressPath = NavigationPath()
        }
    }

    @ViewBuilder
    func destination(for route: Route) -> some View {
        switch route {
        case .setup(let type):
            SetupView(type: type, router: self)
        case .mixBuilder:
            MixBuilderView(router: self)
        case .workout(let plan):
            WorkoutView(plan: plan, router: self)
        case .history:
            HistoryView(router: self)
        case .settings:
            SettingsView(router: self)
        case .benchmarks:
            BenchmarksView(router: self)
        case .myWODs:
            MyWODsView(router: self)
        case .exerciseProgress(let name):
            ExerciseProgressView(name: name)
        }
    }
}
