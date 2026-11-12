import SwiftUI

struct WatchWorkoutView: View {
    @StateObject private var manager = WatchWorkoutManager()
    @Environment(\.dismiss) private var dismiss
    @State private var showFinishDialog = false
    private let plan: WorkoutPlan

    init(plan: WorkoutPlan) {
        self.plan = plan
    }

    var body: some View {
        Group {
            if manager.display.isFinished {
                summary
            } else {
                timer
            }
        }
        .navigationBarBackButtonHidden(true)
        .onAppear { manager.start(plan: plan) }
    }

    // MARK: - Timer

    /// Fixed point sizes scaled to the screen: the clock has to fit on every
    /// watch size and with the largest text setting.
    private var timer: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            VStack(spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(manager.display.label)
                        .font(.system(size: width * 0.085, weight: .black, design: .rounded))
                        .foregroundStyle(phaseColor)
                    Spacer(minLength: 0)
                    if let rounds = manager.display.roundsText {
                        Text("\(rounds) rds")
                            .font(.system(size: width * 0.085, weight: .heavy, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)

                Spacer(minLength: 0)

                Text(manager.display.timeText)
                    .font(.system(size: width * 0.46, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(manager.display.isPaused ? .secondary : .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .frame(maxWidth: .infinity)
                    .contentTransition(.numericText(countsDown: true))

                if let progress = manager.display.progress {
                    GeometryReader { bar in
                        ZStack(alignment: .leading) {
                            Capsule().fill(phaseColor.opacity(0.25))
                            Capsule().fill(phaseColor)
                                .frame(width: bar.size.width * progress)
                        }
                    }
                    .frame(height: 5)
                }

                Spacer(minLength: 0)

                Text(manager.display.isPaused ? "PAUSED · tap to resume" : "Total \(manager.display.totalText)")
                    .font(.system(size: width * 0.075, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(manager.display.isPaused ? .yellow : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            // Same as on iPhone: tap anywhere to pause or resume.
            .onTapGesture { manager.togglePause() }
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    showFinishDialog = true
                } label: {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel("End workout")
            }
            ToolbarItemGroup(placement: .bottomBar) {
                Button {
                    manager.togglePause()
                } label: {
                    Image(systemName: manager.display.isPaused ? "play.fill" : "pause.fill")
                }
                .accessibilityLabel(manager.display.isPaused ? "Resume" : "Pause")

                if manager.display.showsRoundButton {
                    Button {
                        manager.addRound()
                    } label: {
                        Text("+1")
                            .font(.system(size: 20, weight: .black, design: .rounded))
                    }
                    .tint(.green)
                    .accessibilityLabel("Add round")
                }

                Button {
                    manager.advance()
                } label: {
                    Image(systemName: "forward.end.fill")
                }
                .accessibilityLabel("Skip")
            }
        }
        .confirmationDialog("End this workout?", isPresented: $showFinishDialog) {
            Button("Finish & save") { manager.finish() }
            Button("Discard", role: .destructive) {
                manager.discard()
                dismiss()
            }
            Button("Keep going", role: .cancel) {}
        }
    }

    // MARK: - Summary

    private var summary: some View {
        ScrollView {
            VStack(spacing: 6) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(.green)
                Text(manager.display.totalText)
                    .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let rounds = manager.display.roundsText {
                    Text("\(rounds) rounds")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                Text("Saved to iPhone journal")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(.secondary)
                Button("Done") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }
        }
    }

    private var phaseColor: Color {
        switch manager.display.kind {
        case "work": return .green
        case "rest": return .blue
        default: return .yellow
        }
    }
}
