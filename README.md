# LocalWhisper

A native macOS menu bar app for local speech-to-text using [WhisperKit](https://github.com/argmaxinc/WhisperKit). Runs entirely on-device with Apple Silicon acceleration — no cloud, no subscription, no data leaves your Mac.

Built as a free alternative to Superwhisper.

## Features

- **Global hotkeys** — `Option+Space` for English, `Option+Shift+Space` for Norwegian (configurable)
- **On-device transcription** — Uses `large-v3-turbo` model via WhisperKit (CoreML + Neural Engine)
- **Auto-paste** — Transcribed text is copied to clipboard and pasted into the active input field
- **Audio muting** — System audio output is automatically muted during recording and restored after
- **Custom vocabulary** — Add words/phrases per language to bias recognition (e.g. company names, jargon)
- **Microphone selection** — Pick any connected input device or use system default
- **Multi-language** — Supports 20+ languages with per-hotkey language binding
- **Launch at login** — Starts automatically with your Mac
- **Real-time VU meter** — Visual audio level feedback during recording
- **Escape to cancel** — Abort recording at any time

## Requirements

- macOS 14.0+
- Apple Silicon Mac (M1 or later)
- ~1.5 GB disk space for the Whisper model (downloaded on first launch)
- Xcode Command Line Tools or Xcode (for building)
- Microphone permission
- Accessibility permission (for auto-paste)

## Install

```bash
git clone https://github.com/andersrodem/localwhisper.git
cd localwhisper
make install
```

This builds the app and copies it to `/Applications/LocalWhisper.app`. You can then find it in Spotlight and Launchpad.

### First launch

1. Open LocalWhisper from `/Applications` or Spotlight
2. Grant **Microphone** permission when prompted
3. Grant **Accessibility** permission (System Settings > Privacy & Security > Accessibility) — needed for auto-paste
4. The app downloads the Whisper `large-v3-turbo` model (~1.5 GB) on first launch
5. Once the menu bar shows "Ready", you're good to go

> **Note:** After each rebuild/reinstall, you may need to toggle Accessibility permission off and on for the new binary.

## Usage

| Hotkey | Action |
|---|---|
| `Option + Space` | Start/stop recording (English) |
| `Option + Shift + Space` | Start/stop recording (Norwegian) |
| `Escape` | Cancel recording |

1. Press the hotkey — the recording overlay appears with a VU meter
2. Speak
3. Press the hotkey again — transcription begins
4. Text is automatically pasted into whatever input field was active

### Menu bar

Click the waveform icon in the menu bar to see:
- Status and last transcription
- Hotkey reference
- **Settings** — opens a window for microphone selection, custom vocabulary, and preferences

### Custom vocabulary

Open Settings > Custom Words to add domain-specific words or phrases (e.g. "Reitan Retail", "WhisperKit"). These are passed as prompt tokens to bias the Whisper model toward recognizing them correctly. Words are stored per-language.

## Architecture

```
Sources/LocalWhisper/
├── App/
│   ├── LocalWhisperApp.swift      # @main, MenuBarExtra + Settings window
│   ├── AppDelegate.swift          # Orchestration: hotkeys, permissions, model loading
│   └── AppState.swift             # Central state management (ObservableObject)
├── Audio/
│   ├── AudioRecorder.swift        # AVAudioRecorder: 16kHz WAV recording + metering
│   └── AudioDeviceManager.swift   # Core Audio device enumeration
├── Transcription/
│   ├── TranscriptionEngine.swift  # WhisperKit: model download, load, transcribe
│   └── ModelManager.swift         # Model path management
├── Input/
│   ├── HotkeyManager.swift        # Carbon RegisterEventHotKey (system-wide)
│   ├── PasteSimulator.swift       # CGEvent Cmd+V simulation
│   └── MediaController.swift      # Core Audio system mute/unmute
└── UI/
    ├── MenuBarView.swift           # Dropdown menu
    ├── SettingsView.swift          # Settings window (General + Custom Words)
    ├── RecordingOverlay.swift      # Floating recording pill with VU meter
    ├── RecordingPanel.swift        # NSPanel host for the overlay
    └── OnboardingWindow.swift      # First-launch UI
```

### Key design decisions

- **Carbon hotkeys** (`RegisterEventHotKey`) — work globally from any app without Accessibility permission
- **AVAudioRecorder** — records to 16kHz WAV directly (avoids AVAudioEngine format issues on macOS)
- **Core Audio mute** — mutes system output during recording instead of trying to pause individual media players
- **NSPanel** with `.nonactivatingPanel` — overlay floats above all windows without stealing focus
- **WhisperKit** — Apple Silicon native, CoreML + Neural Engine acceleration

## Development

```bash
# Build only
make build

# Build + run from build directory
make run

# Build + install to /Applications
make install

# Clean build artifacts
make clean
```

The project uses Swift Package Manager. Dependencies are fetched automatically on first build.

## License

MIT

## Credits

- [WhisperKit](https://github.com/argmaxinc/WhisperKit) by Argmax for on-device speech recognition
- [OpenAI Whisper](https://github.com/openai/whisper) for the speech recognition model
