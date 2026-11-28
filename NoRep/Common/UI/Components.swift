import SwiftUI

// MARK: - Duration picker (minutes : seconds wheels)

struct DurationPicker: View {
    @Binding var duration: TimeInterval
    var maxMinutes: Int = 90
    var secondStep: Int = 5

    private var minutes: Binding<Int> {
        Binding(
            get: { Int(duration) / 60 },
            set: { duration = TimeInterval($0 * 60 + Int(duration) % 60) }
        )
    }

    private var seconds: Binding<Int> {
        Binding(
            get: { Int(duration) % 60 },
            set: { duration = TimeInterval((Int(duration) / 60) * 60 + $0) }
        )
    }

    var body: some View {
        HStack(spacing: 0) {
            Picker("Minutes", selection: minutes) {
                ForEach(0...maxMinutes, id: \.self) { m in
                    Text("\(m) min").tag(m)
                }
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: .infinity)
            .clipped()

            Picker("Seconds", selection: seconds) {
                ForEach(Array(stride(from: 0, through: 55, by: secondStep)), id: \.self) { s in
                    Text("\(s) sec").tag(s)
                }
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: .infinity)
            .clipped()
        }
        .frame(height: 120)
    }
}

// MARK: - Stepper row

struct StepperRow: View {
    let title: String
    @Binding var value: Int
    var range: ClosedRange<Int>

    var body: some View {
        HStack {
            Text(title)
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            Text("\(value)")
                .font(.system(.title3, design: .rounded).weight(.bold))
                .foregroundStyle(Theme.accent)
                .frame(minWidth: 44)
            Stepper("", value: $value, in: range)
                .labelsHidden()
        }
    }
}

// MARK: - Progress ring

struct ProgressRing: View {
    /// 0...1, nil hides the progress stroke (open-ended segments).
    var progress: Double?
    var color: Color
    var lineWidth: CGFloat = 10

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.15), lineWidth: lineWidth)
            if let progress {
                Circle()
                    .trim(from: 0, to: max(0.001, min(1, progress)))
                    .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.1), value: progress)
            }
        }
    }
}

// MARK: - Big action button

struct BigButton: View {
    let title: String
    var systemImage: String? = nil
    var color: Color = Theme.accent
    var textColor: Color = .black
    var borderColor: Color? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
            }
            .font(.system(.headline, design: .rounded).weight(.heavy))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .foregroundStyle(textColor)
            .glassSurface(
                RoundedRectangle(cornerRadius: 16, style: .continuous),
                tint: color == .clear ? nil : color,
                interactive: true,
                fallback: color,
                border: borderColor
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Card container

struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(RoundedRectangle(cornerRadius: 18, style: .continuous), border: Theme.cardBorder)
    }
}

// MARK: - Hold to confirm

/// Fires only after a continuous press, so a stray tap mid-workout cannot
/// end it. A quick tap only flashes the hint and does not reach the
/// tap-to-pause area underneath.
struct HoldButton<Content: View>: View {
    var duration: TimeInterval = 3
    let action: () -> Void
    @ViewBuilder let content: (_ progress: Double, _ showsHint: Bool) -> Content

    @State private var progress = 0.0
    @State private var showsHint = false

    var body: some View {
        content(progress, showsHint)
            .contentShape(Rectangle())
            .onTapGesture { flashHint() }
            .onLongPressGesture(minimumDuration: duration, maximumDistance: 60) {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                action()
            } onPressingChanged: { pressing in
                if pressing {
                    showsHint = false
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    withAnimation(.linear(duration: duration)) { progress = 1 }
                } else {
                    withAnimation(.easeOut(duration: 0.2)) { progress = 0 }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(Text("Hold to finish"))
            .accessibilityAction { action() }
    }

    private func flashHint() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.easeOut(duration: 0.15)) { showsHint = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(.easeIn(duration: 0.2)) { showsHint = false }
        }
    }
}

/// Fill that grows from the left while a HoldButton is pressed.
struct HoldProgressFill: View {
    let progress: Double
    var color: Color = Theme.accent

    var body: some View {
        GeometryReader { proxy in
            color.opacity(0.45)
                .frame(width: proxy.size.width * progress)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Liquid Glass

extension View {
    /// Liquid Glass on iOS 26 and later. Earlier systems keep the flat
    /// card colour (plus an optional hairline border) the app used before.
    @ViewBuilder
    func glassSurface<S: Shape>(
        _ shape: S,
        tint: Color? = nil,
        interactive: Bool = false,
        fallback: Color = Theme.card,
        border: Color? = nil
    ) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.tint(tint).interactive(interactive), in: shape)
        } else {
            background(fallback, in: shape)
                .overlay(shape.stroke(border ?? .clear, lineWidth: 1))
        }
    }
}

/// Row background for the inset-grouped lists.
struct GlassRowBackground: View {
    var body: some View {
        Rectangle()
            .fill(.clear)
            .glassSurface(Rectangle())
    }
}

// MARK: - App background

/// Near-black with two soft colour glows: Liquid Glass needs something
/// behind it to bend, a flat black backdrop makes it look like grey plastic.
struct AppBackground: View {
    var body: some View {
        ZStack {
            Theme.background
            RadialGradient(
                colors: [Theme.accent.opacity(0.22), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 460
            )
            RadialGradient(
                colors: [Theme.rest.opacity(0.16), .clear],
                center: .bottomTrailing,
                startRadius: 0,
                endRadius: 520
            )
        }
        .ignoresSafeArea()
    }
}
