import SwiftUI

/// Search the library or type any name; tick as many as needed.
/// The athlete's own exercises come first.
struct ExercisePickerView: View {
    let onPick: ([String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var recent: [String] = []
    /// Picked names in tap order: cards appear in the order they were chosen.
    @State private var picked: [String] = []

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func matches(_ name: String) -> Bool {
        trimmed.isEmpty || name.localizedCaseInsensitiveContains(trimmed)
    }

    private var hasExactMatch: Bool {
        let key = TrainingStore.key(trimmed)
        return (recent + ExerciseLibrary.all + picked).contains { TrainingStore.key($0) == key }
    }

    var body: some View {
        NavigationStack {
            List {
                if !trimmed.isEmpty && !hasExactMatch {
                    Section {
                        Button {
                            toggle(trimmed)
                            query = ""
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "plus.circle.fill").foregroundStyle(Theme.accent)
                                Text("Add “\(trimmed)”").foregroundStyle(Theme.textPrimary)
                            }
                            .font(.system(.body, design: .rounded).weight(.semibold))
                        }
                        .listRowBackground(GlassRowBackground())
                    }
                }
                let custom = picked.filter { name in
                    !(recent + ExerciseLibrary.all).contains { TrainingStore.key($0) == TrainingStore.key(name) }
                }
                if !custom.isEmpty {
                    Section("Your own") {
                        ForEach(custom, id: \.self) { row($0) }
                    }
                }
                let mine = recent.filter(matches)
                if !mine.isEmpty {
                    Section("Your exercises") {
                        ForEach(mine, id: \.self) { row($0) }
                    }
                }
                ForEach(ExerciseLibrary.groups) { group in
                    let names = group.names.filter { matches($0) && !recent.contains($0) }
                    if !names.isEmpty {
                        Section(group.title) {
                            ForEach(names, id: \.self) { row($0) }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search or type your own"))
            .onSubmit(of: .search) {
                guard !trimmed.isEmpty else { return }
                if !picked.contains(trimmed) { picked.append(trimmed) }
                query = ""
            }
            .safeAreaInset(edge: .bottom) {
                if !picked.isEmpty {
                    addButton
                }
            }
            .navigationTitle("Add exercises")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDragIndicator(.visible)
        .onAppear { recent = TrainingStore.shared.loggedExerciseNames() }
    }

    private func row(_ name: String) -> some View {
        let isPicked = picked.contains(name)
        return Button {
            toggle(name)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isPicked ? Theme.accent : Theme.textSecondary.opacity(0.6))
                Text(name)
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .listRowBackground(GlassRowBackground())
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private var addButton: some View {
        Button {
            onPick(picked)
            dismiss()
        } label: {
            Text("Add \(picked.count)")
                .font(.system(.headline, design: .rounded).weight(.heavy))
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .glassSurface(RoundedRectangle(cornerRadius: 16, style: .continuous),
                              tint: Theme.accent, interactive: true, fallback: Theme.accent)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .accessibilityIdentifier("picker-add")
    }

    private func toggle(_ name: String) {
        if let index = picked.firstIndex(of: name) {
            picked.remove(at: index)
        } else {
            picked.append(name)
        }
    }
}
