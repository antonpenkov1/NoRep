import SwiftUI

/// Pick a set's weight and reps without typing: wheels, − / + buttons and
/// one-tap presets. The keyboard is one tap away for exact numbers.
struct SetEditorSheet: View {
    let exerciseName: String
    let row: WeekModels.SetRow
    let unit: WeightUnit
    /// (weight in kg, reps, mark the set done)
    let onSave: (Double?, Int?, Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    /// Kept in kilograms so an untouched value is saved back exactly.
    @State private var weightKg: Double = 0
    @State private var reps: Int = 0
    @State private var typing = false
    @State private var weightText = ""
    @State private var repsText = ""
    @FocusState private var focus: Field?

    private enum Field { case weight, reps }

    init(exerciseName: String, row: WeekModels.SetRow, unit: WeightUnit,
         onSave: @escaping (Double?, Int?, Bool) -> Void) {
        self.exerciseName = exerciseName
        self.row = row
        self.unit = unit
        self.onSave = onSave
        let start = row.weightKg != nil || row.reps != nil
            ? LoggedSet(weightKg: row.weightKg, reps: row.reps)
            : (row.lastTime ?? row.above ?? LoggedSet())
        _weightKg = State(initialValue: start.weightKg ?? 0)
        _reps = State(initialValue: start.reps ?? 0)
    }

    var body: some View {
        VStack(spacing: 16) {
            header
            presets
            if typing {
                keyboardFields
            } else {
                HStack(alignment: .top, spacing: 12) {
                    weightColumn
                    repsColumn
                }
            }
            Spacer(minLength: 0)
            actions
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 12)
        .background(AppBackground())
        .presentationDetents([.height(520), .large])
        .presentationDragIndicator(.visible)
    }

    // MARK: - Parts

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(exerciseName)
                    .font(.system(.title3, design: .rounded).weight(.heavy))
                    .foregroundStyle(Theme.textPrimary)
                Text("Set \(row.number)")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            Button {
                toggleTyping()
            } label: {
                Image(systemName: typing ? "dial.medium" : "keyboard")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 40, height: 40)
                    .glassSurface(Circle(), interactive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(typing ? "Use wheels" : "Use keyboard"))
            .accessibilityIdentifier("editor-mode")
        }
    }

    /// One tap instead of scrolling: last time, the set above, plate jumps.
    private var presets: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if let last = row.lastTime, !last.isEmpty {
                    chip(String(localized: "Last time: \(label(last))"), id: "preset-last") {
                        apply(last)
                    }
                }
                if let above = row.above {
                    chip(String(localized: "Set above: \(label(above))"), id: "preset-above") {
                        apply(above)
                    }
                }
                ForEach(unit.jumps, id: \.self) { jump in
                    chip("+\(unit.format(unit.kilograms(jump))) \(unit.symbol)", id: "preset-plus-\(Int(jump))") {
                        changeWeight(by: jump)
                    }
                }
            }
        }
        .scrollClipDisabled()
    }

    private func chip(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(.subheadline, design: .rounded).weight(.bold).monospacedDigit())
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, 14)
                .frame(height: 38)
                .glassSurface(Capsule(), interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private var weightColumn: some View {
        VStack(spacing: 6) {
            stepperHeader(
                value: weightKg > 0 ? unit.format(weightKg) : "–",
                caption: unit.symbol,
                id: "weight",
                minus: { changeWeight(by: -unit.buttonStep) },
                plus: { changeWeight(by: unit.buttonStep) }
            )
            Picker("Weight", selection: weightIndex) {
                ForEach(0...Int(unit.wheelMax / unit.wheelStep), id: \.self) { index in
                    Text(index == 0 ? "–" : unit.format(unit.kilograms(Double(index) * unit.wheelStep)))
                        .font(.system(.title3, design: .rounded).weight(.bold).monospacedDigit())
                        .tag(index)
                }
            }
            .pickerStyle(.wheel)
            .frame(height: 150)
            .clipped()
        }
        .frame(maxWidth: .infinity)
    }

    private var repsColumn: some View {
        VStack(spacing: 6) {
            stepperHeader(
                value: reps > 0 ? "\(reps)" : "–",
                caption: String(localized: "reps"),
                id: "reps",
                minus: { reps = max(0, reps - 1) },
                plus: { reps = min(100, reps + 1) }
            )
            Picker("Reps", selection: $reps) {
                ForEach(0...100, id: \.self) { value in
                    Text(value == 0 ? "–" : "\(value)")
                        .font(.system(.title3, design: .rounded).weight(.bold).monospacedDigit())
                        .tag(value)
                }
            }
            .pickerStyle(.wheel)
            .frame(height: 150)
            .clipped()
        }
        .frame(width: 130)
    }

    private func stepperHeader(value: String, caption: String, id: String,
                               minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack(spacing: 4) {
            roundButton("minus", label: "Less", id: "\(id)-minus", action: minus)
            VStack(spacing: 0) {
                Text(value)
                    .font(.system(size: 30, weight: .black, design: .rounded).monospacedDigit())
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                    .accessibilityIdentifier("\(id)-value")
                Text(caption)
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            roundButton("plus", label: "More", id: "\(id)-plus", action: plus)
        }
    }

    private func roundButton(_ icon: String, label: LocalizedStringKey, id: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { action() }
        } label: {
            Image(systemName: icon)
                .font(.body.weight(.heavy))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 40, height: 40)
                .glassSurface(Circle(), interactive: true)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(id)
    }

    private var keyboardFields: some View {
        HStack(spacing: 12) {
            typedField($weightText, placeholder: unit.symbol, field: .weight, keyboard: .decimalPad)
            Text("×")
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(Theme.textSecondary)
            typedField($repsText, placeholder: String(localized: "reps"), field: .reps, keyboard: .numberPad)
                .frame(width: 110)
        }
        .padding(.vertical, 8)
        .onChange(of: weightText) { _, text in
            if focus == .weight { weightKg = unit.parse(text) ?? 0 }
        }
        .onChange(of: repsText) { _, text in
            if focus == .reps { reps = Int(text) ?? 0 }
        }
    }

    private func typedField(_ text: Binding<String>, placeholder: String, field: Field, keyboard: UIKeyboardType) -> some View {
        TextField("", text: text, prompt: Text(placeholder).foregroundStyle(Theme.textSecondary.opacity(0.5)))
            .font(.system(size: 34, weight: .heavy, design: .rounded).monospacedDigit())
            .foregroundStyle(Theme.textPrimary)
            .multilineTextAlignment(.center)
            .keyboardType(keyboard)
            .focused($focus, equals: field)
            .frame(height: 64)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(focus == field ? 0.12 : 0.06))
            )
            .accessibilityIdentifier("type-\(field == .weight ? "weight" : "reps")")
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Button {
                save(markDone: false)
            } label: {
                Text("Save")
                    .font(.system(.headline, design: .rounded).weight(.heavy))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .glassSurface(RoundedRectangle(cornerRadius: 16, style: .continuous), interactive: true)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("editor-save")

            Button {
                save(markDone: true)
            } label: {
                Label("Done", systemImage: "checkmark")
                    .font(.system(.headline, design: .rounded).weight(.heavy))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .glassSurface(RoundedRectangle(cornerRadius: 16, style: .continuous),
                                  tint: Theme.work, interactive: true, fallback: Theme.work)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("editor-done")
        }
    }

    // MARK: - Logic

    private var weightIndex: Binding<Int> {
        Binding(
            get: { Int((unit.display(weightKg) / unit.wheelStep).rounded()) },
            set: { index in
                // Moving the wheel snaps to its grid; leaving it alone keeps the exact value.
                if index != Int((unit.display(weightKg) / unit.wheelStep).rounded()) {
                    weightKg = unit.kilograms(Double(index) * unit.wheelStep)
                }
            }
        )
    }

    /// "82.5 × 5", "82.5 kg" or "5 reps".
    private func label(_ set: LoggedSet) -> String {
        switch (set.weightKg, set.reps) {
        case let (w?, r?): return "\(unit.format(w)) × \(r)"
        case let (w?, nil): return "\(unit.format(w)) \(unit.symbol)"
        case let (nil, r?): return "× \(r)"
        default: return "–"
        }
    }

    private func changeWeight(by displayStep: Double) {
        let next = min(unit.wheelMax, max(0, unit.display(weightKg) + displayStep))
        // Snap to the wheel grid so ± and the wheel always agree.
        weightKg = unit.kilograms((next / unit.wheelStep).rounded() * unit.wheelStep)
        syncTexts()
    }

    private func apply(_ set: LoggedSet) {
        withAnimation(.snappy(duration: 0.2)) {
            weightKg = set.weightKg ?? 0
            reps = set.reps ?? 0
        }
        syncTexts()
    }

    private func toggleTyping() {
        typing.toggle()
        if typing {
            syncTexts()
            focus = .weight
        } else {
            focus = nil
        }
    }

    private func syncTexts() {
        weightText = weightKg > 0 ? unit.format(weightKg) : ""
        repsText = reps > 0 ? "\(reps)" : ""
    }

    private func save(markDone: Bool) {
        onSave(weightKg > 0 ? weightKg : nil, reps > 0 ? reps : nil, markDone)
        dismiss()
    }
}
