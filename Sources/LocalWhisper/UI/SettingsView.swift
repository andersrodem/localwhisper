import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var newEnglishWord = ""
    @State private var newNorwegianWord = ""

    var body: some View {
        TabView {
            generalTab
                .tabItem { Label("General", systemImage: "gear") }
            vocabularyTab
                .tabItem { Label("Custom Words", systemImage: "text.badge.plus") }
        }
        .frame(width: 480, height: 400)
    }

    // MARK: - General

    private var generalTab: some View {
        Form {
            Section("Hotkeys") {
                LabeledContent("\u{2325}Space") { Text("English").foregroundStyle(.secondary) }
                LabeledContent("\u{2325}\u{21E7}Space") { Text("Norwegian").foregroundStyle(.secondary) }
                LabeledContent("\u{238B} Escape") { Text("Cancel").foregroundStyle(.secondary) }
            }

            Section("Microphone") {
                Picker("Input Device", selection: $appState.selectedMicrophoneUID) {
                    Text("System Default").tag("default")
                    ForEach(appState.availableMicrophones) { mic in
                        Text(mic.name).tag(mic.uid)
                    }
                }
            }

            Section("Preferences") {
                Toggle("Launch at Login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in
                        try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                    }
            }

            if !AXIsProcessTrusted() {
                Section {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text("Accessibility permission needed for auto-paste.")
                        Spacer()
                        Button("Open Settings") {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { appState.refreshMicrophones() }
    }

    // MARK: - Custom Words

    private var vocabularyTab: some View {
        HSplitView {
            wordList(
                title: "English",
                words: $appState.englishVocabulary,
                newWord: $newEnglishWord
            )
            wordList(
                title: "Norwegian",
                words: $appState.norwegianVocabulary,
                newWord: $newNorwegianWord
            )
        }
        .padding()
    }

    private func wordList(title: String, words: Binding<[String]>, newWord: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)

            List {
                ForEach(words.wrappedValue, id: \.self) { word in
                    HStack {
                        Text(word)
                        Spacer()
                        Button {
                            words.wrappedValue.removeAll { $0 == word }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(minHeight: 200)

            HStack {
                TextField("Add word or phrase...", text: newWord)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit {
                        addWord(to: words, from: newWord)
                    }
                Button("Add") {
                    addWord(to: words, from: newWord)
                }
                .disabled(newWord.wrappedValue.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            Text("These words bias Whisper to recognize them correctly.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 200)
    }

    private func addWord(to words: Binding<[String]>, from newWord: Binding<String>) {
        let trimmed = newWord.wrappedValue.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !words.wrappedValue.contains(trimmed) else { return }
        words.wrappedValue.append(trimmed)
        newWord.wrappedValue = ""
    }
}
