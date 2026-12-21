import SwiftUI

struct SettingsView: View {
    @AppStorage(PlaybackSettings.readAheadKey) private var readAhead: Int = PlaybackSettings.defaultReadAhead
    @AppStorage("selectedReadingTheme") private var selectedTheme = "velaris"
    @AppStorage("customReadingThemes") private var customThemeData = Data()
    @State private var showingThemeCreator = false
    @State private var editingTheme: ReadingTheme?

    private var groupedThemes: [(String, [ReadingTheme])] {
        _ = customThemeData
        let themes = ReadingTheme.all + ReadingTheme.custom
        let categories = Array(NSOrderedSet(array: themes.map(\.category))) as? [String] ?? []
        return categories.map { category in (category, themes.filter { $0.category == category }) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(Array(groupedThemes.enumerated()), id: \.offset) { item in
                        Section {
                            ForEach(item.element.1) { theme in
                                ThemeChoiceRow(theme: theme, isSelected: selectedTheme == theme.id) {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                        selectedTheme = theme.id
                                    }
                                }
                                .listRowBackground(Color(hex: theme.card).opacity(0.75))
                                .listRowSeparator(.hidden)
                                .swipeActions(edge: .trailing) {
                                    if isCustom(theme) {
                                        Button(role: .destructive) {
                                            deleteTheme(theme)
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                        Button {
                                            editingTheme = theme
                                        } label: {
                                            Label("Edit", systemImage: "pencil")
                                        }
                                        .tint(Theme.accent)
                                    }
                                }
                                .contextMenu {
                                    if isCustom(theme) {
                                        Button {
                                            editingTheme = theme
                                        } label: {
                                            Label("Edit", systemImage: "pencil")
                                        }
                                        Button(role: .destructive) {
                                            deleteTheme(theme)
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                    }
                                }
                            }
                        } header: {
                            Text(item.element.0)
                                .font(Theme.meta(.caption, .semibold))
                                .foregroundStyle(Theme.secondaryText)
                        }
                    }
                } header: {
                    Text("Reading atmosphere")
                        .font(Theme.title(.subheadline, .semibold))
                        .foregroundStyle(Theme.secondaryText)
                } footer: {
                    Text("Choose a palette and decorative style for your shelf and player, or make one that feels like your own.")
                        .font(Theme.meta(.footnote))
                        .foregroundStyle(Theme.secondaryText)
                }

                Section {
                    Button {
                        showingThemeCreator = true
                    } label: {
                        Label("Create a custom theme", systemImage: "plus.circle.fill")
                            .font(Theme.meta(.headline, .semibold))
                    }
                    .frame(minHeight: 44)
                    .listRowBackground(Theme.surface.opacity(0.75))
                } header: {
                    Text("Your themes")
                        .font(Theme.title(.subheadline, .semibold))
                        .foregroundStyle(Theme.secondaryText)
                } footer: {
                    Text("Swipe a custom theme left, or press and hold it, to edit or delete it.")
                        .font(Theme.meta(.footnote))
                        .foregroundStyle(Theme.secondaryText)
                }

                Section {
                    Picker("Read-ahead buffer", selection: $readAhead) {
                        ForEach(PlaybackSettings.readAheadOptions, id: \.self) { seconds in
                            Text(PlaybackSettings.label(for: seconds)).tag(seconds)
                        }
                    }
                    .pickerStyle(.inline)
                    .accessibilityIdentifier("read_ahead_picker")
                    .listRowBackground(Theme.surface.opacity(0.75))
                } header: {
                    Text("Streaming")
                        .font(Theme.title(.subheadline, .semibold))
                        .foregroundStyle(Theme.secondaryText)
                } footer: {
                    Text("How much audio is loaded ahead while streaming. A longer buffer rides out weak connections but uses more data. Changes apply immediately, even while a book is playing. Downloaded chapters are not affected.")
                        .font(Theme.meta(.footnote))
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .font(Theme.meta(.body))
            .foregroundStyle(Theme.foreground)
            .tint(Theme.accent)
            .scrollContentBackground(.hidden)
            .listRowSeparator(.hidden)
            .background(AppBackground())
            .navigationTitle("Settings")
            .sheet(isPresented: $showingThemeCreator) {
                ThemeCreatorView(selectedTheme: $selectedTheme, editing: nil)
            }
            .sheet(item: $editingTheme) { theme in
                ThemeCreatorView(selectedTheme: $selectedTheme, editing: theme)
            }
            .sensoryFeedback(.selection, trigger: selectedTheme)
        }
    }

    private func isCustom(_ theme: ReadingTheme) -> Bool {
        theme.id.hasPrefix("custom-")
    }

    private func deleteTheme(_ theme: ReadingTheme) {
        let remaining: [ReadingTheme] = ReadingTheme.custom.filter { $0.id != theme.id }
        if let data = try? JSONEncoder().encode(remaining) {
            customThemeData = data
        }
        if selectedTheme == theme.id {
            selectedTheme = "velaris"
        }
    }
}

private struct ThemeChoiceRow: View {
    let theme: ReadingTheme
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(spacing: 0) {
                    Color(hex: theme.background)
                    Color(hex: theme.card)
                    Color(hex: theme.accent)
                }
                .frame(width: 42, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color(hex: theme.text).opacity(0.25)))

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(theme.name)
                            .font(Theme.font(theme.font, .headline, .semibold))
                            .foregroundStyle(Color(hex: theme.text))
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color(hex: theme.accent))
                        }
                    }
                    Text(theme.mood)
                        .font(Theme.font(theme.secondaryFont, .caption, .regular))
                        .foregroundStyle(Color(hex: theme.text).opacity(0.72))
                        .lineLimit(2)
                }
            }
            .contentShape(Rectangle())
            .frame(minHeight: 60)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct ThemeCreatorView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedTheme: String
    private let editing: ReadingTheme?
    @State private var name: String
    @State private var category: String
    @State private var background: String
    @State private var card: String
    @State private var text: String
    @State private var accent: String
    @State private var font: String
    @State private var detailFont: String
    @State private var motif: String

    init(selectedTheme: Binding<String>, editing: ReadingTheme?) {
        _selectedTheme = selectedTheme
        self.editing = editing
        _name = State(initialValue: editing?.name ?? "")
        _category = State(initialValue: editing?.category ?? "My custom theme")
        _background = State(initialValue: editing?.background ?? "242229")
        _card = State(initialValue: editing?.card ?? "44414C")
        _text = State(initialValue: editing?.text ?? "F0EAE4")
        _accent = State(initialValue: editing?.accent ?? "BBA5D8")
        _font = State(initialValue: editing?.font ?? "Serif")
        _detailFont = State(initialValue: editing?.secondaryFont ?? "Sans")
        _motif = State(initialValue: editing?.effectiveMotif ?? "stars")
    }

    private let fontOptions = ["Serif", "Sans", "Rounded", "Condensed"]
    private let motifOptions: [(String, String)] = [
        ("stars", "Cute stars"), ("hearts", "Hearts"), ("desire", "Dark desire"),
        ("magnifier", "Magnifying glasses"), ("books", "Books"), ("rain", "Rain"),
        ("fog", "Fog & moons"), ("waves", "Waves"), ("sun", "Sunshine"),
        ("leaves", "Forest floor"), ("dots", "Halftone dots"),
        ("corkboard", "Corkboard grid"), ("vignette", "Soft vignette"), ("none", "None")
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Theme name", text: $name)
                    TextField("Mood or genre", text: $category)
                    Picker("Title font", selection: $font) {
                        ForEach(fontOptions, id: \.self) { Text($0) }
                    }
                    Picker("Metadata & controls font", selection: $detailFont) {
                        ForEach(fontOptions, id: \.self) { Text($0) }
                    }
                    Picker("Background decoration", selection: $motif) {
                        ForEach(motifOptions, id: \.0) { option in
                            Text(option.1).tag(option.0)
                        }
                    }
                } header: {
                    Text("Identity")
                }

                Section {
                    colorField("Background", value: $background)
                    colorField("Cards", value: $card)
                    colorField("Text", value: $text)
                    colorField("Accent", value: $accent)
                } header: {
                    Text("Palette · hex colors")
                } footer: {
                    Text("Tap a swatch to pick a color, or type a six-digit hex code without #.")
                }

                Section("Preview") {
                    HStack(spacing: 14) {
                        Image(systemName: "book.closed.fill")
                            .font(.title2)
                            .foregroundStyle(Color(hex: accent))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(name.isEmpty ? "Your next chapter" : name)
                                .font(Theme.font(font, .headline, .semibold))
                            Text("A little atmosphere goes a long way")
                                .font(Theme.font(detailFont, .caption, .regular))
                                .opacity(0.75)
                        }
                        Spacer()
                        Image(systemName: "sparkles")
                            .foregroundStyle(Color(hex: accent))
                    }
                    .foregroundStyle(Color(hex: text))
                    .padding(14)
                    .background(Color(hex: card), in: RoundedRectangle(cornerRadius: 16))
                    .background {
                        MotifCanvas(motif: motif, main: Color(hex: text), accent: Color(hex: accent))
                    }
                    .listRowBackground(Color(hex: background))
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color(hex: background).ignoresSafeArea())
            .navigationTitle(editing == nil ? "New theme" : "Edit theme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveTheme() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func colorField(_ title: String, value: Binding<String>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("RRGGBB", text: value)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .multilineTextAlignment(.trailing)
                .font(.system(.body, design: .monospaced))
                .frame(width: 100)
                .onChange(of: value.wrappedValue) { _, newValue in
                    value.wrappedValue = String(newValue.uppercased().filter { $0.isHexDigit }.prefix(6))
                }
            ColorPicker("", selection: Binding<Color>(
                get: { Color(hex: value.wrappedValue) },
                set: { value.wrappedValue = $0.hexString }
            ), supportsOpacity: false)
            .labelsHidden()
            .frame(width: 44, height: 44)
        }
    }

    private func saveTheme() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let theme = ReadingTheme(
            id: editing?.id ?? "custom-\(UUID().uuidString)", name: cleanName,
            category: category.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "My custom theme" : category.trimmingCharacters(in: .whitespacesAndNewlines),
            mood: "A personal color story, made by you.", background: normalized(background, fallback: "242229"),
            card: normalized(card, fallback: "44414C"), text: normalized(text, fallback: "F0EAE4"),
            accent: normalized(accent, fallback: "BBA5D8"), font: font,
            detailFont: detailFont, motif: motif
        )
        var themes = ReadingTheme.custom
        if let index = themes.firstIndex(where: { $0.id == theme.id }) {
            themes[index] = theme
        } else {
            themes.append(theme)
        }
        if let data = try? JSONEncoder().encode(themes) {
            UserDefaults.standard.set(data, forKey: "customReadingThemes")
            selectedTheme = theme.id
        }
        dismiss()
    }

    private func normalized(_ value: String, fallback: String) -> String {
        value.count == 6 ? value : fallback
    }
}
