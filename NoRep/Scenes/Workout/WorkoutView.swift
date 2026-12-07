import SwiftUI
import Charts

@MainActor
final class WorkoutViewStore: ObservableObject {
    @Published var tick = WorkoutSceneModels.Tick.ViewModel(
        state: .idle,
        blockTitle: "",
        label: "",
        timeText: "",
        phaseColor: Theme.accent,
        progress: nil,
        totalLine: "",
        nextUpLine: nil,
        noteText: nil,
        showsRoundButton: false,
        roundsText: "",
        showsDoneSegment: false,
        showsSkip: false
    )
    @Published var summary: WorkoutSceneModels.Summary.ViewModel?

    var interactor: WorkoutBusinessLogic!
    var router: WorkoutRoutingLogic!

    func displayTick(_ viewModel: WorkoutSceneModels.Tick.ViewModel) {
        tick = viewModel
    }

    func displaySummary(_ viewModel: WorkoutSceneModels.Summary.ViewModel) {
        summary = viewModel
    }
}

enum WorkoutSceneFactory {
    @MainActor
    static func make(plan: WorkoutPlan, router appRouter: AppRouter) -> WorkoutViewStore {
        let store = WorkoutViewStore()
        let presenter = WorkoutPresenter()
        presenter.display = store
        store.interactor = WorkoutInteractor(plan: plan, presenter: presenter)
        store.router = WorkoutRouter(appRouter: appRouter)
        return store
    }
}

struct WorkoutView: View {
    @StateObject private var store: WorkoutViewStore
    @State private var showAbandonDialog = false
    @State private var showFullNote = false
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var isLandscape: Bool { verticalSizeClass == .compact }

    init(plan: WorkoutPlan, router: AppRouter) {
        _store = StateObject(wrappedValue: WorkoutSceneFactory.make(plan: plan, router: router))
    }

    var body: some View {
        ZStack {
            // The background reaches the screen edges, so it catches taps in
            // the safe-area margins too; buttons on top still get their own taps.
            background
                .contentShape(Rectangle())
                .onTapGesture {
                    if store.summary == nil { store.interactor.togglePause() }
                }

            if let summary = store.summary {
                SummaryView(summary: summary, interactor: store.interactor) {
                    store.router.routeToRoot()
                }
            } else {
                GeometryReader { proxy in
                    ZStack {
                        if proxy.size.width > proxy.size.height {
                            landscapeContent(height: proxy.size.height)
                        } else {
                            timerContent
                        }
                    }
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(isLandscape && store.summary == nil ? .hidden : .visible, for: .navigationBar)
        // The workout owns the whole screen: no tab bar under the controls.
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            if store.summary == nil {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showAbandonDialog = true
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.bold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        OrientationLock.rotate(toLandscape: true)
                    } label: {
                        Image(systemName: "rectangle.landscape.rotate")
                            .font(.body.weight(.bold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .accessibilityLabel(Text("Landscape"))
                }
            }
        }
        .confirmationDialog("End this workout?", isPresented: $showAbandonDialog, titleVisibility: .visible) {
            Button("Finish & save") {
                store.interactor.finishEarly()
            }
            Button("Discard", role: .destructive) {
                store.interactor.abandon()
                store.router.routeToRoot()
            }
            Button("Keep going", role: .cancel) {}
        }
        .sheet(isPresented: $showFullNote) {
            NoteSheet(title: store.tick.blockTitle, text: store.tick.noteText ?? "")
        }
        .onAppear {
            OrientationLock.allowLandscape()
            store.interactor.start()
        }
        .onDisappear { OrientationLock.lockPortrait() }
        .onChange(of: store.summary != nil) { _, finished in
            if finished { OrientationLock.lockPortrait() }
        }
    }

    // MARK: - Landscape: giant clock for reading across the gym

    private func landscapeContent(height: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                Button {
                    showAbandonDialog = true
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.bold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 36, height: 36)
                        .glassSurface(Circle())
                }
                .buttonStyle(.plain)
                Text(store.tick.label)
                    .font(.system(.title2, design: .rounded).weight(.black))
                    .foregroundStyle(store.tick.phaseColor)
                Text(store.tick.blockTitle)
                    .font(.system(.subheadline, design: .rounded).weight(.heavy))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                Spacer()
                if store.tick.state == .paused {
                    Text("PAUSED")
                        .font(.system(.headline, design: .rounded).weight(.black))
                        .foregroundStyle(Theme.prepare)
                        .tracking(2)
                }
                Text(store.tick.totalLine)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                Button {
                    OrientationLock.rotate(toLandscape: false)
                } label: {
                    Image(systemName: "rectangle.portrait.rotate")
                        .font(.body.weight(.bold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 36, height: 36)
                        .glassSurface(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Portrait"))
            }

            Spacer(minLength: 0)
            Text(store.tick.timeText)
                .font(.timerDigits(height * 0.7))
                .foregroundStyle(store.tick.state == .paused ? Theme.textSecondary : Theme.textPrimary)
                .minimumScaleFactor(0.3)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .contentTransition(.numericText(countsDown: true))
            Spacer(minLength: 0)

            if let progress = store.tick.progress {
                GeometryReader { bar in
                    ZStack(alignment: .leading) {
                        Capsule().fill(store.tick.phaseColor.opacity(0.15))
                        Capsule().fill(store.tick.phaseColor)
                            .frame(width: bar.size.width * progress)
                    }
                }
                .frame(height: 8)
                .allowsHitTesting(false)
                .padding(.bottom, 10)
            }

            HStack(spacing: 12) {
                HoldButton(action: { store.interactor.finishEarly() }) { progress, showsHint in
                    // Both stay in the tree: swapping views mid-press would
                    // restart the hold.
                    ZStack {
                        Image(systemName: "flag.checkered")
                            .font(.title3.weight(.bold))
                            .opacity(showsHint ? 0 : 1)
                        Text("Hold 3 s")
                            .font(.system(.caption, design: .rounded).weight(.heavy))
                            .opacity(showsHint ? 1 : 0)
                    }
                    .foregroundStyle(Theme.accent)
                    .frame(width: 64, height: 46)
                    .background(HoldProgressFill(progress: progress))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .glassSurface(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .accessibilityLabel(Text("Finish"))
                .accessibilityIdentifier("finish-hold")
                if store.tick.showsRoundButton {
                    Button {
                        store.interactor.addRound()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill")
                            Text("ROUND")
                            Text("·").foregroundStyle(Theme.textSecondary)
                            Text(store.tick.roundsText)
                        }
                        .font(.system(.headline, design: .rounded).weight(.heavy))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .glassSurface(
                    RoundedRectangle(cornerRadius: 14, style: .continuous),
                    tint: Theme.work.opacity(0.35),
                    interactive: true,
                    fallback: Theme.work.opacity(0.18)
                )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Theme.work.opacity(0.5), lineWidth: 1.5)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(store.tick.state != .running)
                } else {
                    Text(store.tick.noteText ?? store.tick.nextUpLine ?? "")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .allowsHitTesting(false)
                }
                if store.tick.showsDoneSegment || store.tick.showsSkip {
                    landscapeButton("forward.end.fill", color: Theme.textSecondary) {
                        store.interactor.advanceSegment()
                    }
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
        // Digits and labels sit on top of the background tap target, so the
        // whole layout has to catch the tap itself (buttons still win).
        .contentShape(Rectangle())
        .onTapGesture {
            store.interactor.togglePause()
        }
    }

    private func landscapeButton(_ systemImage: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3.weight(.bold))
                .foregroundStyle(color)
                .frame(width: 64, height: 46)
                .glassSurface(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var background: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            RadialGradient(
                colors: [store.tick.phaseColor.opacity(store.tick.state == .paused ? 0.05 : 0.16), .clear],
                center: .center,
                startRadius: 0,
                endRadius: 420
            )
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.4), value: store.tick.phaseColor)
        }
    }

    private var timerContent: some View {
        VStack(spacing: 0) {
            header
            noteHint
            Spacer()
            dial
            Spacer()
            roundSection
            controls
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
        .contentShape(Rectangle())
        .onTapGesture {
            store.interactor.togglePause()
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text(store.tick.blockTitle)
                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                .foregroundStyle(Theme.textSecondary)
                .tracking(1.5)
            Text(store.tick.label)
                .font(.system(.title2, design: .rounded).weight(.black))
                .foregroundStyle(store.tick.phaseColor)
                .tracking(1)
        }
        .padding(.top, 8)
    }

    @ViewBuilder
    private var noteHint: some View {
        if let note = store.tick.noteText {
            Button {
                showFullNote = true
            } label: {
                Text(note)
                    .font(.system(.footnote, design: .rounded).weight(.medium))
                    .foregroundStyle(Theme.textPrimary.opacity(0.85))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassSurface(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.top, 10)
        }
    }

    private var dial: some View {
        ZStack {
            ProgressRing(progress: store.tick.progress, color: store.tick.phaseColor, lineWidth: 12)
            VStack(spacing: 8) {
                Text(store.tick.timeText)
                    .font(.timerDigits(88))
                    .foregroundStyle(Theme.textPrimary)
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
                    .padding(.horizontal, 36)
                    .contentTransition(.numericText(countsDown: true))
                Text(store.tick.totalLine)
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                if store.tick.state == .paused {
                    Text("PAUSED")
                        .font(.system(.caption, design: .rounded).weight(.black))
                        .foregroundStyle(Theme.prepare)
                        .tracking(2)
                    Text("Tap to resume")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .frame(maxWidth: 340, maxHeight: 340)
        .aspectRatio(1, contentMode: .fit)
    }

    @ViewBuilder
    private var roundSection: some View {
        if store.tick.showsRoundButton {
            Button {
                store.interactor.addRound()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "plus.circle.fill")
                    Text("ROUND")
                    Text("·").foregroundStyle(Theme.textSecondary)
                    Text(store.tick.roundsText)
                }
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .foregroundStyle(Theme.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .glassSurface(
                    RoundedRectangle(cornerRadius: 16, style: .continuous),
                    tint: Theme.work.opacity(0.35),
                    interactive: true,
                    fallback: Theme.work.opacity(0.18)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Theme.work.opacity(0.5), lineWidth: 1.5)
                )
            }
            .buttonStyle(.plain)
            .disabled(store.tick.state != .running)
            .padding(.bottom, 12)
        } else if let nextUp = store.tick.nextUpLine {
            Text(nextUp)
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .padding(.bottom, 20)
        }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            HoldButton(action: { store.interactor.finishEarly() }) { progress, showsHint in
                controlLabel(
                    systemImage: "flag.checkered",
                    label: showsHint ? "Hold 3 s" : "Finish",
                    color: Theme.accent,
                    holdProgress: progress
                )
            }
            .accessibilityLabel(Text("Finish"))
                .accessibilityIdentifier("finish-hold")

            controlButton(
                systemImage: store.tick.state == .paused ? "play.fill" : "pause.fill",
                label: store.tick.state == .paused ? "Resume" : "Pause",
                color: Theme.textPrimary,
                prominent: true
            ) {
                store.interactor.togglePause()
            }

            if store.tick.showsDoneSegment || store.tick.showsSkip {
                controlButton(
                    systemImage: "forward.end.fill",
                    label: store.tick.showsDoneSegment ? "Done" : "Skip",
                    color: Theme.textSecondary
                ) {
                    store.interactor.advanceSegment()
                }
            } else {
                controlButton(systemImage: "forward.end.fill", label: "Skip", color: Theme.textSecondary.opacity(0.3)) {}
                    .disabled(true)
            }
        }
    }

    private func controlButton(
        systemImage: String,
        label: LocalizedStringKey,
        color: Color,
        prominent: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            controlLabel(systemImage: systemImage, label: label, color: color, prominent: prominent)
        }
        .buttonStyle(.plain)
    }

    private func controlLabel(
        systemImage: String,
        label: LocalizedStringKey,
        color: Color,
        prominent: Bool = false,
        holdProgress: Double = 0
    ) -> some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.title2.weight(.bold))
            Text(label)
                .font(.system(.caption2, design: .rounded).weight(.bold))
        }
        .foregroundStyle(prominent ? Color.black : color)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(HoldProgressFill(progress: holdProgress))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .glassSurface(
            RoundedRectangle(cornerRadius: 16, style: .continuous),
            tint: prominent ? Theme.textPrimary : nil,
            interactive: true,
            fallback: prominent ? Theme.textPrimary : Theme.card,
            border: Theme.cardBorder
        )
    }
}

// MARK: - Full note sheet

private struct NoteSheet: View {
    let title: String
    let text: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    Text(text)
                        .font(.system(.title3, design: .rounded).weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.medium])
    }
}

// MARK: - Summary

private struct SummaryView: View {
    let summary: WorkoutSceneModels.Summary.ViewModel
    let interactor: WorkoutBusinessLogic
    let onDone: () -> Void

    @State private var name: String
    @State private var note: String
    @State private var isRx: Bool?
    @State private var feeling: Int?
    @State private var shareImage: Image?
    @State private var savedToLibrary = false

    private static let feelings = ["🤕", "😮‍💨", "😐", "💪", "🔥"]

    init(summary: WorkoutSceneModels.Summary.ViewModel, interactor: WorkoutBusinessLogic, onDone: @escaping () -> Void) {
        self.summary = summary
        self.interactor = interactor
        self.onDone = onDone
        _name = State(initialValue: summary.name)
        _note = State(initialValue: summary.note)
        _isRx = State(initialValue: summary.isRx)
        _feeling = State(initialValue: summary.feeling)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                if let prLine = summary.prLine {
                    prBanner(prLine)
                }
                scoreCard
                if !summary.roundDurations.isEmpty {
                    splitsCard
                }
                detailsCard
                Button {
                    interactor.saveAsWOD()
                    savedToLibrary = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: savedToLibrary ? "bookmark.fill" : "bookmark")
                        Text(savedToLibrary ? "SAVED TO MY WODS" : "SAVE AS WOD")
                    }
                    .font(.system(.headline, design: .rounded).weight(.heavy))
                    .foregroundStyle(savedToLibrary ? Theme.work : Theme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .glassSurface(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(savedToLibrary ? Theme.work.opacity(0.4) : Theme.cardBorder)
                    )
                }
                .buttonStyle(.plain)
                .disabled(savedToLibrary)
                if let shareImage {
                    ShareLink(
                        item: shareImage,
                        preview: SharePreview(summary.name, image: shareImage)
                    ) {
                        HStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.up")
                            Text("SHARE RESULT")
                        }
                        .font(.system(.headline, design: .rounded).weight(.heavy))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .glassSurface(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Theme.cardBorder)
                        )
                    }
                }
                BigButton(title: "DONE", systemImage: "checkmark") {
                    saveEdits()
                    onDone()
                }
                .padding(.top, 4)
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .task(id: summary) {
            shareImage = renderShareCard()
        }
    }

    @MainActor
    private func renderShareCard() -> Image? {
        let dateText = Date().formatted(date: .abbreviated, time: .omitted)
        let renderer = ImageRenderer(content: ShareCardView(summary: summary, dateText: dateText))
        renderer.scale = 3
        guard let uiImage = renderer.uiImage else { return nil }
        return Image(uiImage: uiImage)
    }

    private var header: some View {
        VStack(spacing: 10) {
            Image(systemName: summary.isPR ? "bell.fill" : "checkmark.seal.fill")
                .font(.system(size: 56))
                .foregroundStyle(summary.isPR ? Theme.prepare : Theme.work)
            Text(summary.isPR ? "NEW PR — RING THE BELL" : "WORKOUT DONE")
                .font(.system(.title3, design: .rounded).weight(.black))
                .foregroundStyle(Theme.textPrimary)
                .tracking(2)
        }
        .padding(.top, 8)
    }

    private func prBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: summary.isPR ? "trophy.fill" : "chart.line.uptrend.xyaxis")
            Text(text)
                .font(.system(.subheadline, design: .rounded).weight(.bold))
        }
        .foregroundStyle(summary.isPR ? Color.black : Theme.textPrimary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .glassSurface(
            RoundedRectangle(cornerRadius: 12, style: .continuous),
            tint: summary.isPR ? Theme.prepare : nil,
            fallback: summary.isPR ? Theme.prepare : Theme.card
        )
    }

    private var scoreCard: some View {
        Card {
            VStack(spacing: 14) {
                HStack {
                    Text("Time")
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Text(summary.totalText)
                        .font(.system(.title2, design: .rounded).weight(.black))
                        .foregroundStyle(Theme.accent)
                }
                if let rounds = summary.roundsText {
                    Divider().overlay(Theme.cardBorder)
                    HStack {
                        Text("Score")
                            .foregroundStyle(Theme.textSecondary)
                        Spacer()
                        Text(rounds)
                            .font(.system(.body, design: .rounded).weight(.bold))
                            .foregroundStyle(Theme.work)
                    }
                }
                Divider().overlay(Theme.cardBorder)
                Text(summary.detail)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var splitsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("ROUND SPLITS")
                    .font(.sectionLabel)
                    .foregroundStyle(Theme.textSecondary)
                Chart {
                    ForEach(Array(summary.roundDurations.enumerated()), id: \.offset) { index, seconds in
                        BarMark(
                            x: .value("Round", index + 1),
                            y: .value("Seconds", seconds)
                        )
                        .foregroundStyle(Theme.accent.gradient)
                        .cornerRadius(4)
                    }
                    if summary.roundDurations.count > 1 {
                        RuleMark(y: .value("Average", summary.roundDurations.reduce(0, +) / Double(summary.roundDurations.count)))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: min(summary.roundDurations.count, 10))) { _ in
                        AxisValueLabel().foregroundStyle(Theme.textSecondary)
                    }
                }
                .chartYAxis {
                    AxisMarks { value in
                        AxisGridLine().foregroundStyle(Theme.cardBorder)
                        AxisValueLabel {
                            if let seconds = value.as(Double.self) {
                                Text(TimeFormat.clock(seconds))
                            }
                        }
                        .foregroundStyle(Theme.textSecondary)
                    }
                }
                .frame(height: 140)
            }
        }
    }

    private var detailsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("NAME · used for PR tracking")
                        .font(.sectionLabel)
                        .foregroundStyle(Theme.textSecondary)
                    TextField("Fran, Murph, «Monday hell»…", text: $name)
                        .textFieldStyle(.plain)
                        .font(.system(.body, design: .rounded).weight(.bold))
                        .foregroundStyle(Theme.textPrimary)
                }
                Divider().overlay(Theme.cardBorder)
                VStack(alignment: .leading, spacing: 6) {
                    Text("WORKOUT")
                        .font(.sectionLabel)
                        .foregroundStyle(Theme.textSecondary)
                    TextField("21-15-9 thrusters / pull-ups…", text: $note, axis: .vertical)
                        .textFieldStyle(.plain)
                        .lineLimit(2...5)
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                }
                Divider().overlay(Theme.cardBorder)
                HStack(spacing: 10) {
                    rxButton("RX", value: true)
                    rxButton("SCALED", value: false)
                    Spacer()
                    ForEach(Array(Self.feelings.enumerated()), id: \.offset) { index, emoji in
                        Button {
                            feeling = feeling == index + 1 ? nil : index + 1
                            saveEdits()
                        } label: {
                            Text(emoji)
                                .font(.system(size: 22))
                                .opacity(feeling == index + 1 ? 1 : (feeling == nil ? 0.7 : 0.3))
                                .scaleEffect(feeling == index + 1 ? 1.25 : 1)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .onChange(of: name) { saveEdits() }
        .onChange(of: note) { saveEdits() }
    }

    private func rxButton(_ title: String, value: Bool) -> some View {
        Button {
            isRx = isRx == value ? nil : value
            saveEdits()
        } label: {
            Text(title)
                .font(.system(.caption, design: .rounded).weight(.black))
                .foregroundStyle(isRx == value ? Color.black : Theme.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    isRx == value ? Theme.work : Theme.background,
                    in: Capsule()
                )
                .overlay(Capsule().strokeBorder(Theme.cardBorder))
        }
        .buttonStyle(.plain)
    }

    private func saveEdits() {
        interactor.updateSummary(WorkoutSceneModels.SummaryEdit(
            name: name,
            note: note,
            isRx: isRx,
            feeling: feeling
        ))
    }
}
