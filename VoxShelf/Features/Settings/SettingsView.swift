import SwiftUI

struct SettingsView: View {
    @AppStorage(PlaybackSettings.readAheadKey) private var readAhead: Int = PlaybackSettings.defaultReadAhead

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Read-ahead buffer", selection: $readAhead) {
                        ForEach(PlaybackSettings.readAheadOptions, id: \.self) { seconds in
                            Text(PlaybackSettings.label(for: seconds)).tag(seconds)
                        }
                    }
                    .pickerStyle(.inline)
                    .accessibilityIdentifier("read_ahead_picker")
                } header: {
                    Text("Streaming")
                } footer: {
                    Text("How much audio is loaded ahead while streaming. A longer buffer rides out weak connections but uses more data. Changes apply immediately, even while a book is playing. Downloaded chapters are not affected.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("Settings")
            .sensoryFeedback(.selection, trigger: readAhead)
        }
    }
}
