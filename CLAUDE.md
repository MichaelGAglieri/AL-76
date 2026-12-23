# AL-76 — map for AI assistants

A voice assistant for macOS (Swift, SwiftPM; internal names still say JARVIS), with ports for Windows
(`windows/`, C# .NET + WPF) and Linux (`linux/`), and an iPhone/iPad app (`iPhone/`). Read this map first and
open only the files it points to: the project is large, so do not explore it file by file.

## Never read or search these (large or generated)
`build/`, `.build/`, `windows/out/`, `linux/out/`, `Vendor/`, `Campioni_voce/`, `*.pdf`, `local/` (except when
asked), `Package.resolved`.

## Mac app: `Sources/JARVIS/`
- **Start and state:** `App.swift` (launch, windows, menu bar) · `Core/Assistant.swift` (the brain: state, listening →
  command → answer, alerts; split into `Core/Assistant+*.swift` by topic) · `Core/Config.swift` (every setting,
  saved in Application Support/JARVIS/config.json).
- **A sentence becomes an action (no model):** `Core/PhraseDictionary.swift` (misheard words fixed first) →
  `Core/InstantCommand.swift` (whole-sentence commands: apps, volume, TV, music…) → `Core/DirectCommand.swift`
  (sessions, mail, agenda, weather, sums, exams…; reports, past study, alarms, files in `Core/DirectCommand+Study.swift`),
  run in `Core/Assistant+DirectCommands.swift`.
  `Core/KnownCommands.swift` lists examples. Everything else goes to the model.
- **Model and tools:** `AI/Tools.swift` (every tool the model can call, and their code) · `AI/Persona.swift`
  (system prompt) · `AI/ClaudeBridge.swift`, `AI/CloudBrains.swift` (Claude/ChatGPT/Gemini CLIs) · `AI/Ollama.swift`
  (local model) · `AI/Transcriber.swift` (Whisper) · `AI/MCPServer.swift`.
- **Sleep and crashes:** `Core/SystemWatch.swift` (`asleep`: no voice or audio with the lid closed; `sistema.log`, `blocchi/`) ·
  `Sources/ObjCGuard/` (catches AVFAudio's exceptions) · crash reports in ~/Library/Logs/DiagnosticReports/JARVIS-*.ips.
- **Voice:** `Audio/AudioInput.swift` (mic, wake word) · `Audio/VoiceGate.swift` · `Audio/SpeechEngine.swift` and
  `Audio/VoicePipeline.swift` (Qwen3 TTS, streamed) · `Core/VoicePrint.swift`, `Core/Assistant+Voiceprint.swift`.
- **Proactive alerts:** `Core/Initiative.swift` (appointments, reminders, study breaks, battery, morning briefing).
- **Actions on the Mac:** `Actions/` — `MacActions` (apps, windows, volume), `AppControl` (UI of other apps),
  `MailActions`/`MailStore`, `CalendarActions`, `WebActions` (web pages, weather), `NewsFeed`, `PDFTools`,
  `VisionActions`, `TVControl`, `UniversityClient` + `Booklet` (university portal, exams), `DiagramTool`.
- **Study and memory:** `Personal/ActivityTracker.swift` (study sessions, hours) · `StudyPlan` · `Flashcards` ·
  `NotesIndex` · `MemoryStore` · `Dictation`.
- **Robotics:** `Robotics/` — `BambuPrinter` + `BambuStudioControl` (3D printer), `RobotConsoleClient` +
  `RobotOperatorChannel` (real robot arm), `RosBridge`, `ArduinoActions`.
- **iPhone link:** `Core/PhoneBridge.swift`, `Core/PhoneLink.swift`, `Core/Assistant+Phone.swift`, `Core/ScreenShare.swift`.
- **Screen (HUD):**
  - `HUD/Reactor.swift` (sphere and reactor), `HUD/Satellite.swift`, `HUD/CompactReactor.swift`.
  - `HUD/Plancia.swift` + `PlanciaDay.swift` (the dashboard), `HUD/QuickMenu.swift` (right-click menu).
  - `HUD/TypeBar.swift` (⌃⌥T writing bar), `HUD/Onboarding.swift`, `HUD/PermissionsPage.swift`.
  - `SettingsView.swift` holds all of Impostazioni, one `Page` case per section.
- **The robottino** (`HUD/Robot/`): `RobotKit.swift` (rig, face, animation loop `Robot.update`, speech bubble) ·
  `RobotExtras.swift` (accessories, focus ring, confetti, alert sign) · `RobotLife.swift` (study levels, weather,
  sleep) · `RobotNucleus.swift` (its window: mood from AL-76's state, walking, mouse) · `RobotGLTF.swift` (model loader).
  The 3D model is the user's own file in Application Support/JARVIS/Companion and must never go into the repo.

## Build, test, run
- `swift build` to compile; `scripts/test.sh` for the unit tests (`tests/unit/`, Swift Testing).
- `scripts/build.sh --install`: signed app into /Applications and launch.
- Live tests without a microphone: debug hooks in `Core/Assistant+DebugHooks.swift`. They need `developerMode`
  in config.json; turn it off again (quit, edit, relaunch) when done.
- Version: `Resources/Info.plist` (CFBundleShortVersionString). Each version gets an entry in `CHANGELOG.md`
  (English) and `CHANGELOG.it.md` (Italian).

## Other parts
- Windows: `windows/` (map of Swift ↔ C# in `windows/MAPPA_SWIFT_CSHARP.md`, plan in `docs/PIANO_WINDOWS.it.md`).
  Windows work never changes the Mac sources.
- Linux: `linux/` (map in `linux/MAPPA_WINDOWS_LINUX.md`, plan in `docs/PIANO_LINUX.it.md`).
- iPhone/iPad: `iPhone/JARVISPhone` (Xcode project), autonomous: `Assistant+Local.swift` (request → fixed command → brain),
  `PhoneTools.swift` (native tools), `PhoneBrain.swift` (Apple on-device, Claude, OpenAI, Gemini), `PhoneVoice.swift` (voice and
  transcription), `RobotView.swift`, `PhoneSettings.swift`; `Assistant.swift` holds state and the link to the Mac. Files shared
  with the Mac are listed by hand in the pbxproj: they must also compile for iOS (`#if os(macOS)` for AppKit).
  Simulator test without a Mac: `--muted --test-alone --test-text "a||b"`, log in Documents/prova.log.

## Conventions
- Code comments in English; user-facing text and the user's messages in Italian.
- Show visual changes as previews before putting them in the app.
- Never commit secrets, `local.env` or personal data; examples in tests and docs are invented.
