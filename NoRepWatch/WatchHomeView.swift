import SwiftUI

struct WatchHomeView: View {

    var body: some View {
        List {
            Section("Quick start") {
                NavigationLink(value: WatchConfig(type: .emom)) {
                    row("EMOM", detail: "Rounds × interval", color: .red)
                }
                NavigationLink(value: WatchConfig(type: .amrap)) {
                    row("AMRAP", detail: "Count rounds with +1", color: .green)
                }
                NavigationLink(value: WatchConfig(type: .forTime)) {
                    row("For Time", detail: "Race the cap", color: .orange)
                }
                NavigationLink(value: WatchConfig(type: .tabata)) {
                    row("Tabata", detail: "8 × 20/10", color: .blue)
                }
            }
        }
        .navigationTitle("NoRep")
        .navigationDestination(for: WatchConfig.self) { config in
            WatchConfigView(config: config)
        }
        .navigationDestination(for: WorkoutPlan.self) { plan in
            WatchWorkoutView(plan: plan)
        }
    }

    private func row(_ title: String, detail: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(.headline, design: .rounded).weight(.heavy))
                .foregroundStyle(color)
            Text(detail)
                .font(.system(.caption2, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

struct WatchConfig: Hashable {
    var type: WorkoutType
}

struct WatchConfigView: View {
    let config: WatchConfig

    @State private var rounds = 10
    @State private var minutes = 10
    @State private var intervalSeconds = 60
    @State private var tabataRounds = 8
    @State private var workSeconds = 20
    @State private var restSeconds = 10

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                switch config.type {
                case .emom:
                    WatchValueRow(title: "Rounds", value: $rounds, range: 1...60, step: 1) { "\($0)" }
                    WatchValueRow(title: "Every", value: $intervalSeconds, range: 10...600, step: 10) {
                        TimeFormat.clock(TimeInterval($0))
                    }
                case .amrap:
                    WatchValueRow(title: "Minutes", value: $minutes, range: 1...90, step: 1) { "\($0)" }
                case .forTime:
                    WatchValueRow(title: "Time cap, min", value: $minutes, range: 1...90, step: 1) { "\($0)" }
                case .tabata:
                    WatchValueRow(title: "Rounds", value: $tabataRounds, range: 1...30, step: 1) { "\($0)" }
                    WatchValueRow(title: "Work", value: $workSeconds, range: 5...120, step: 5) { "\($0)s" }
                    WatchValueRow(title: "Rest", value: $restSeconds, range: 5...120, step: 5) { "\($0)s" }
                case .mix:
                    EmptyView()
                }

                NavigationLink(value: plan) {
                    Label("Start", systemImage: "play.fill")
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .padding(.top, 4)
            }
        }
        .navigationTitle(config.type.title)
    }

    private var plan: WorkoutPlan {
        let block: WorkoutBlock
        switch config.type {
        case .emom: block = .emom(EmomConfig(rounds: rounds, interval: TimeInterval(intervalSeconds)))
        case .amrap: block = .amrap(AmrapConfig(duration: TimeInterval(minutes * 60)))
        case .forTime: block = .forTime(ForTimeConfig(isCapEnabled: true, timeCap: TimeInterval(minutes * 60)))
        case .tabata: block = .tabata(TabataConfig(rounds: tabataRounds, work: TimeInterval(workSeconds), rest: TimeInterval(restSeconds)))
        case .mix: block = .amrap(AmrapConfig())
        }
        return WorkoutPlan(type: config.type, blocks: [MixBlock(block: block)], countdown: 5)
    }
}

/// "−  value  +" row with fixed font sizes, so it fits with large text on.
/// The Digital Crown changes the value too.
struct WatchValueRow: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int
    let format: (Int) -> String

    @State private var crown = 0.0

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
            HStack(spacing: 6) {
                stepButton("minus", delta: -step)
                Text(format(value))
                    .font(.system(size: 24, weight: .bold, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                stepButton("plus", delta: step)
            }
        }
        .padding(6)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
        .focusable()
        .digitalCrownRotation($crown, from: -1000, through: 1000, by: 1, sensitivity: .low, isContinuous: true)
        .onChange(of: crown) { old, new in
            let delta = Int(new.rounded()) - Int(old.rounded())
            if delta != 0 { change(by: delta * step) }
        }
    }

    private func stepButton(_ symbol: String, delta: Int) -> some View {
        Button {
            change(by: delta)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .frame(width: 34, height: 34)
        }
        .buttonStyle(.plain)
        .background(Color.white.opacity(0.15), in: Circle())
    }

    private func change(by delta: Int) {
        value = min(range.upperBound, max(range.lowerBound, value + delta))
    }
}
