# AL-76

**A personal voice assistant for your computer: macOS and Windows today, Linux on the way.** You call it with
**"Ehi Al"** (or with a name you choose), ask in Italian or English, and it answers with its voice and acts on the
computer: apps, files, calendar, mail, study, music, robotics.

> 🚧 **Work in progress.** AL-76 is a hobby project that changes every week. The Mac version is used every day;
> the Windows version is a **preview** being tested on real PCs; Linux is being planned. Expect rough edges, and
> please report problems as [issues](../../issues).

## Which version do I need?

| Platform | Status | How to get it | Guide |
|---|---|---|---|
| **Windows 10 and 11** | Preview (0.1.x), tested on real PCs | **Download the installer** `AL-76-Setup-…-x64.exe` from the latest `windows-v…` release on the [Releases page](../../releases) (currently [0.1.5](../../releases/tag/windows-v0.1.5)). No building, no administrator rights. | [`windows/README.md`](windows/README.md) |
| **macOS** (Apple Silicon) | Used daily, the most complete | Built from the source on your Mac with Xcode (no installer yet) | [Installation guide](INSTALL.md) · [macOS version](#macos-version) below |
| **iPhone and iPad** | Companion app | A remote for the Mac or the Windows PC: talk to AL-76 and see the computer's screen | [iPhone and iPad app](#iphone-and-ipad-app) |
| **Linux** | Planned | Not available yet | — |

> **Windows users:** you do not need anything from the rest of this page. Open the
> [Releases page](../../releases), download the installer from the newest `windows-v…` release and follow
> [`windows/README.md`](windows/README.md).

## How it started, and where it is going

AL-76 was born on a Mac, simply because its author uses a Mac: the first versions were a personal assistant for
one person's studies, robotics lab and 3D printer, written in Swift for macOS, with apps for iPhone and iPad.

It is now growing into an assistant for **anyone, on any computer**:

- **Windows**: rewritten from scratch in C# (.NET 10, WPF) and made for everyone, not only for its author: any
  school, job or city. A guided setup asks your name, what you use it for and which brain to use; the call follows
  the name you choose; robotics, the phone link and the university portal are optional modules you turn on.
- **Linux**: coming soon. It will reuse the core of the Windows version, so the same features reach Linux desktops.
- **macOS** stays the reference version, where new ideas usually appear first and are then brought to Windows.

The versions share ideas and behaviour, not code: each one is written for its own system.

## What it can do

The details differ by platform (see each guide), but the idea is the same everywhere:

- **Voice first.** It listens for the call, transcribes with Whisper on your computer, answers with a neural or
  system voice, and stops when you say "basta" or "stop". A writing bar is there when you cannot talk.
- **Your choice of brain.** Simple commands (time, timers, volume, apps, reminders…) run with no AI at all. For
  the rest it uses the subscription you already have, Claude, ChatGPT (Codex) or Gemini, or a local model through
  Ollama, with no paid API. A **Without AI** mode turns every model off.
- **Hands off the computer.** It opens and drives apps, finds and opens files and PDFs, reads the screen, controls
  music and volume, and asks for confirmation only for what matters (purchases, passwords, sending mail).
- **Study and work.** Time tracking with breaks and reports, study plan and exams, flashcards, timetable,
  questions answered from your own notes, a morning briefing; on Windows also university portals (Esse3).
- **Robotics and making** (optional): ROS 2, Arduino, a Bambu Lab printer, Robot Console.
- **Private by design.** Audio, transcripts, memory and files stay on your computer; only what a brain or a web
  search needs leaves it.

## Why "AL-76"

> In Isaac Asimov's story *Robot AL-76 Goes Astray* (1942), a robot built to work in the mines on the Moon gets
> lost on Earth, in the hills of Virginia. There are no proper tools around, so it builds its own from the scrap
> in a shack, and the device turns out far more powerful than the factory's. Randolph Payne, the man who finds it
> and keeps it, simply calls it "Al". This assistant is a robot of the same kind, put together at home from what
> was at hand.

Until version 1.30.61 the Mac version was published as **JARVIS**, after the AI of Iron Man, and woke up to the
word "Jarvis". As it grew into something of its own it got its own name and a call that sounds like calling a
friend, "Ehi Al" (16 November 2026). The repository keeps its old name in the address, `AL-76_ex-JARVIS`.

| Name | Mac versions | Call | Get it |
|------|----------|------|--------|
| **JARVIS** | 1.0 – **1.30.61**, the last one published as JARVIS | "Jarvis" | tag [`jarvis-1.30.61`](../../tree/jarvis-1.30.61) · [zip](../../archive/refs/tags/jarvis-1.30.61.zip) · `git checkout jarvis-1.30.61` |
| **AL-76** | from **1.30.64** on | "Ehi Al" | this branch (`main`) |

Versions 1.30.62 and 1.30.63 (diagrams and the ROBOTTINO) were never published on their own: they are part of
AL-76 1.30.64. JARVIS and AL-76 share the same internal identifiers on the Mac (bundle id, data folder, Keychain,
iPhone pairing): moving from one to the other keeps settings, data and macOS permissions, but they are not meant
to be installed side by side.

## Repository layout

| Folder | What it is |
|---|---|
| [`windows/`](windows) | the Windows version (C#, .NET 10, WPF), its tests and installer scripts: see [`windows/README.md`](windows/README.md) |
| `Sources/`, `Resources/`, `scripts/`, `tests/` | the macOS version (Swift) |
| `iPhone/` | the iPhone and iPad companion app |
| [`CHANGELOG.md`](CHANGELOG.md), [`INSTALL.md`](INSTALL.md), [`Manual_AL-76.pdf`](Manual_AL-76.pdf) | history, installation guide and manual of the macOS version |

## macOS version

A personal voice assistant for macOS, with companion apps for iPhone and iPad. It runs locally on the Mac: it
listens for the call "Ehi Al", understands Italian and English, answers with a neural voice, acts on the Mac
(apps, calendar, mail, timers, files…) and knows your robotics projects. When more power is needed it switches to
Claude through your Claude subscription, with no paid API.

- **Local first.** Speech recognition (Whisper on the Neural Engine), the local model (Gemma 4 via
  Ollama) and the neural voices (Qwen3, Kokoro) all run on the Mac.
- **Hands off the Mac.** It opens and drives apps, reads the screen, controls music, the TV and a 3D
  printer, and asks for confirmation only for purchases, passwords and sending email.
- **Robotics.** ROS 2, a simulated ROS 2 + Webots lab, Robot Console, Arduino and Bambu Studio.
- **iPhone and iPad.** Talk to AL-76 from the phone, at home or away (Tailscale), and see and control
  the Mac screen as an H.264 video stream over an encrypted link.

> AL-76 speaks Italian as its main language (answers in English when you speak English), so many voice
> commands and app labels are in Italian. Full manual: [`Manual_AL-76.pdf`](Manual_AL-76.pdf). Version
> history: [`CHANGELOG.md`](CHANGELOG.md). Installation guide: [`INSTALL.md`](INSTALL.md).

### Requirements

- A Mac with Apple Silicon and macOS 15 or later; 16 GB of RAM is the practical minimum for the
  local model, 24 GB is comfortable.
- Xcode (for the Swift toolchain and the iPhone app) and Homebrew.
- An Apple Development certificate (Xcode › Settings › Accounts). A stable signature lets macOS
  remember the app's permissions between builds.
- Optional: a Claude subscription and Claude Code (`claude`), Tailscale, an iPhone or iPad.
- For mail: Full Disk Access for AL-76 (System Settings › Privacy & Security), so it reads Mail's index on
  disk in under a second; without it AL-76 asks Mail through AppleScript, which is slow with a large inbox.

### Installation

The complete guide, from a clean Mac to the app on your phone, is in [`INSTALL.md`](INSTALL.md). In short:

```bash
cp local.env.example local.env   # then edit it, see below
./scripts/setup.sh
```

`setup.sh` installs Ollama and the local model, the neural voices, builds the app and copies it to
`/Applications`. Whisper downloads itself on first launch (about 800 MB, then about a minute of
optimisation for the Neural Engine).

`local.env` holds values that are specific to your Mac and stays out of Git:

| Variable | Meaning |
|---|---|
| `JARVIS_BUNDLE_ID` | bundle identifier of the Mac app, e.g. `com.yourname.jarvis`. macOS ties microphone, screen and accessibility permissions to it, so do not change it after the first launch |
| `JARVIS_IPHONE_BUNDLE_ID` | bundle identifier of the iPhone and iPad app |
| `JARVIS_TEAM` | Team ID of your Apple account, needed to install on iPhone and iPad |

Then open the settings (⚙︎) or `~/Library/Application Support/JARVIS/config.json` and add your own
values. The ones in the code are neutral examples:

| Key | Meaning |
|---|---|
| `userName` | how AL-76 addresses you |
| `userFullName`, `userAbout` | your full name and one line about you, in English, for the model's instructions |
| `vocabulary` | names and acronyms Whisper should spell correctly |
| `notesFolders` | folders searched by "search my notes" (default `~/Documents/Appunti`) |
| `labProject` | the ROS 2 project of the simulated lab (default `~/Projects/ros2_lab`) |

After a code change, rebuild and reinstall:

```bash
./scripts/build.sh --install
```

The tests (since 1.30.83) check the model-free commands, the answers to AL-76's own questions and the wake word on invented phrases; on the Mac where AL-76 is used they also replay the real phrases of `voce.log` and `diagnostica.log` and report those understood differently from last time (snapshot in `local/`, never published):

```bash
scripts/test.sh
```

For Claude, log in once:

```bash
claude auth login --claudeai
```

### Quick start

- Say **"Ehi Al"** followed by the command ("Ehi Al, what time is it?"), or just "Ehi Al" and wait for the beep.
- When you ask it to do something it acknowledges at once ("Right away, sir") and then works. During actions
  (apps, clicks, robot, printer, music) it does not narrate the steps: at the end it says only "Done", the result,
  the error or the question it needs. Questions and conversation get a full answer.
- A protocol with `"sintetico": true` in protocolli.json is a sequence of actions: it acknowledges at once and speaks only at the end.
- Or press **⌃⌥Space** (Control + Option + Space) and speak. Press it again to interrupt. With AirPods, a press
  on the stem does the same while AL-76 uses their microphone.
- Or press **⌃⌥T** and type: a small bar opens right under the SATELLITE (next to the sphere when its window is
  open, where you can drag it by the keyboard icon). Return sends, Esc closes it. The answer is written under the
  bar and AL-76 stays silent; the speaker icon on the bar makes it read the answer aloud as well.
- Long sentences are fine: a short command ends after 0.8 s of silence, a longer sentence waits up to 1.7 s, so you
  can pause to think.
- "Stop" or "cancel" ("basta", "annulla") stop it. It answers in the language you speak.
- **Esc** hides the sphere; AL-76 keeps listening. A **double click** on the sphere shrinks it to the SATELLITE.
  AL-76's menu-bar icon (the robot's head) brings it back.
- AL-76 starts at login (can be turned off in ⚙︎ › System).

### What it can do on the Mac

| Area | Examples |
|---|---|
| Apps | "open Visual Studio Code", "quit Safari and Netflix", "which apps are open?" |
| System | "volume to 30", "mute", "turn on dark mode", "how is the battery?", "how hot is the Mac?" (chip, disk and battery sensors, busiest processes) |
| Music | "play the Study playlist", "next track", "what's playing?" (Apple Music, library and catalog) |
| Files and projects | "which robotics projects do I have?", "open MioRobot in VS Code", "find the firmware file" |
| Calendar and reminders | "what's on tomorrow?", "remind me to buy servos tomorrow at 9", "delete the robot review event" |
| News | "what's in the news?", "news about humanoid robots?", "go on, more news" (robotics, AI, devices, tech from news sites, with the source) |
| Mail | "any new mail?" (important first, advertising only counted), "Rossi's mail is important", "ignore Booking's mail", "search mail about the payment", "read me the one from Marco", "write to Marco that…" (sent only after your "yes") |
| Web | "search for the latest ROS 2 release", "what's the weather?", "open github.com" |
| Timers and Shortcuts | "25 minute study timer", "how long is left?", "run the Home shortcut" |
| Memory | "remember that the chemistry exam is on 15 December", "what do you remember about me?" |
| Study | "I'm starting to study Chemistry", "quiz me on Chemistry", "make flashcards on Fourier series" |
| Study plan | "the Physics 1 exam is on 20 January, I want to study it 6 hours a week", "how is studying going?", "what should I study today?"; summary at 21:00 |
| Breaks and reports | "let's take a break" (10-minute timer, then "shall we resume?"), at the end of a session AL-76 asks what to write in its report and reminds you of it next time, then offers five flashcards on the topic |
| Notes | "what do my notes say about capacitors?" → answers quoting document and page; with no result it retries other spellings (giacobiana → jacobian) |
| Code | "look at the code I'm writing", "comment it without changing the indentation", "put it back" (the file open in VS Code, with a backup) |
| PDF | "combine these PDFs into one", "save pages 1-3 as a new PDF", "rename the file", "save this page as PDF" |
| Streaming | "put on Rick and Morty on Netflix" (Netflix, Prime Video, YouTube web apps) |
| Briefing | "Ehi Al, good morning" → weather, appointments, reminders, important mail, study, projects and three or four news items |
| Vision | "explain this error", "what's wrong in this schematic?", "summarise this page", "look at the camera" |
| TV | "turn on the TV", "open Netflix on the TV" (Samsung Tizen on the local network) |
| Protocols | one phrase, several actions: study mode, end of study, good morning, good night (`protocolli.json`) |

The first time it uses Calendar, Reminders, Mail, Contacts, Music, the screen or the camera, macOS asks
for permission once.

### Robotics

| System | Examples | Notes |
|---|---|---|
| **Simulated lab** (ROS 2 + Webots) | "start the lab", "sposta campione a in postazione 1", "lab status" | lab commands are in Italian; simulation only |
| **ROS 2** (any topic, domain 42) | "which nodes and topics are running?", "what does /laboratorio/stato publish?" | publishing runs at once |
| **Robot Console** | "connect to Robot Console", "how is the robot?", "pick and place from Part to Bin" | moves run at once, except a move the model judges dangerous |
| **Arduino** | "which boards are connected?", "compile the firmware", "what does the serial port say?" | busy ports are never touched |
| **Bambu Studio and printer** | "how is the print going?", "unload the filament", "print the gripper", "stop the print" | through Bambu Studio's buttons, because the firmware rejects direct commands |

**"Ehi Al, stop!"** ("ferma il robot", "ferma tutto") stops Robot Console and the lab at once.

**Robot Console**: in Robot Console open Diagnostics and ROS2 › Python API, press **Start local API** and
**Copy this session's token**, then say "Ehi Al, connect to Robot Console". The token stays in memory only.
On the real robot, Robot Console's own approval still applies.

The ROS 2 bridge (`Resources/ros_bridge.py`) starts on the first request inside the pixi environment of
`labProject` and closes with AL-76.

### iPhone and iPad app

A second app, in `iPhone/`, that works on its own: the fixed commands, iOS's own tools (calendar, reminders, timers,
alarms, weather, study…) and an AI of your choice, Apple Intelligence on the device or Claude, ChatGPT or Gemini with
your own API key. The link to the Mac is optional and adds what iOS does not allow: files, mail, printer, TV, robot.
It shows the robottino when the 3D model is on the Mac that builds it, the neural sphere otherwise. You can say "Ehi Al" with
the app open, tap or hold the microphone, type, or use Siri ("Hey Siri, talk to AL-76") and the Action button.

- **Off by default.** Nothing listens on the network until you enable "iPhone app link" in the settings.
- **Encrypted.** TLS with a pre-shared key on port 47831. The key comes from a 20-character code (100 random
  bits) that never travels over the network: you pair with a QR code. Addresses outside the local network
  and Tailscale are refused.
- **Face ID** at every opening, before connecting.
- **Away from home** with Tailscale on both devices, also on 4G/5G.
- **Fast voice**: AL-76's voice reaches the phone in pieces of 0.3 s while it is being generated.
- **Mac screen on the phone**: H.264 video at the Mac's resolution, up to 30 fps, Display P3 colour,
  hardware encoded; on a slow link the quality drops, not the smoothness.
- **Manual control, like a trackpad**: with control on the screen stays still; one sliding finger only moves
  the cursor; press and hold (a short tap is felt) then slide to drag (moves windows, selects text); hold
  without moving for a right click; tap to click, double tap to double click; two fingers scroll, pinch zooms,
  and three fingers or the hand button move the zoomed view; plus a keyboard.
- **Not from the phone**: moving robots, uploading to Arduino, changing filament, publishing on ROS,
  confirming Touch ID actions, leaving privacy mode. A "yes" counts only on the side that asked.
- One device at a time: the Mac follows the last one opened; the other pauses ("Use here" to switch).
- Every connection, refusal and action goes to `audit.log` with source `iphone`.

Step-by-step guide, with what you need and the 7-day expiry: [`INSTALL.md`](INSTALL.md).
In short: connect the iPhone or iPad with a cable and double-click `Installa su iPhone e iPad.command`
(it reads the team and bundle identifier from `local.env`), or open `iPhone/JARVISPhone.xcodeproj` in Xcode,
pick your team in Signing & Capabilities and press Run. With a free Apple account the app must be
reinstalled every 7 days (it warns two days before); pairing and settings are kept.

### HUD and NUCLEUS

- **HUD**: the neural sphere alone, in a borderless window that wraps it closely. No buttons and no state label
  around it (only privacy mode and errors are written). Drag it to move it; double-click it to go back to the
  SATELLITE.
- **Plancia** (control deck): one window in the style of the Settings, with four sections in its sidebar:
  **Dialogo** (what was said and typed, with a field to type), **Giornata** (session in progress, today's and
  the week's totals, sessions, reports and flashcards due), **Stato** (modules and log) and **Pensiero**
  (thought). At the top you pick the brain and, with Claude, the model. Any section can be detached into a
  small window to keep beside the robot. It opens with ⌃⌥K, from the quick menu and from the **Plancia** menu on
  the left of the menu bar (⌘1–⌘4 for the sections); it remembers its place and section and reopens at launch if
  it was left open. For a quick line the ⌃⌥T typing bar stays, hanging from the robot or the SATELLITE.
- **Quick menu**: the same menu, with the same rows, on AL-76's menu-bar icon (the robot's head) and on the
  right click of the robot, the SATELLITE, the reactor and the sphere: speak, type, new conversation, Plancia
  and sections, brain, privacy, sphere, the robot's rows (corner and speech bubble), settings.
- **Thought**: a request activity log. It shows the route, tools,
  queries, files consulted, domains found, outcomes and errors. It keeps up to 300 lines in memory and clears on “New conversation”.
- **NUCLEUS**: shrinks AL-76 to a small window. In the **SATELLITE** style (the default) it is a detailed 3D
  satellite that floats above every window, on every desktop and over full-screen apps; the other styles stay
  on the desktop, above the wallpaper and below every app window. There is one on every display, kept within its own display. It pulses while
  AL-76 listens or speaks; a click opens the HUD around it on that display (if the HUD is open on another
  display, it shrinks there first).
- The animation runs at 30 fps while AL-76 works, 12 while waiting, 6 after a minute, and stops when hidden.

### The ROBOTTINO companion (optional 3D model)

Besides the reactor and the satellite, the NUCLEUS can be a small 3D robot that floats on jet flames, acts out
AL-76's states, walks along the bottom edge of the screen and answers typed questions in a speech bubble. The
3D model is **not** in this repository; download it yourself, it is free:

1. Open ["Mini Robot" by Onur on Sketchfab](https://sketchfab.com/3d-models/mini-robot-3454c84d6eff4a9dabbfadbfd1f56524) (a free Sketchfab account is needed) and choose
   **Download 3D Model › glTF**.
2. Unzip it into `~/Library/Application Support/JARVIS/Companion/`, so that `scene.gltf`, `scene.bin` and the
   `textures` folder sit directly in it. Optional, to save memory: `sips -Z 1024 textures/*` in that folder.
3. Settings (⚙︎) › SATELLITE › Aspetto: **Robottino**. Without the model the satellite is shown.

Credit, as the licence requires: this work is based on "Mini Robot" (https://sketchfab.com/3d-models/mini-robot-3454c84d6eff4a9dabbfadbfd1f56524) by Onur (https://sketchfab.com/onurpearl),
licensed under CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/).

### Brains: Gemma and Claude

With internet, **Claude Sonnet** answers through Claude Code (`claude -p`) and your subscription; without
internet, **Gemma 4 12B** answers locally through Ollama. AL-76 starts a small **MCP server** on 127.0.0.1,
protected by a token that changes at every launch, so Claude uses the same tools as the local model.

- "use Claude" / "back to local" switch brain; "ask Claude …" sends one request only.
- "use Opus", "switch to Sonnet", "use Haiku" pick the Claude model (also from the chips at the top of the Plancia).
- Offline, Gemma takes over automatically and the panel shows "OFFLINE · GEMMA ANSWERS".
- **When it does not understand**: after two failed requests in a row, or a correction ("you didn't get it"),
  it asks **Claude Opus**, which works out what you meant, runs it, and adds up to three misheard words to
  Whisper's vocabulary.
- `Core/MemoryGuard.swift` unloads Gemma from RAM when free memory drops below 20 % and reloads it only
  when there is room again.
- **No AI** (since 1.30.84): from Settings › Brain, the quick menu, the "Senza IA" chip at the top of the Plancia or by voice
  ("disattiva l'IA" / "riattiva l'IA") AL-76 uses no model at all — no Claude, ChatGPT, Gemini or Gemma, not even the notes'
  meaning model (word search stays). It runs only the commands it knows; hearing, voice and voiceprint stay. A compound
  request ("che ore sono e quanta batteria ho") is split and the known parts are done; for the rest it says it cannot and
  suggests the two nearest known commands (`Core/KnownCommands.swift`).
- **How many requests need no model**: every request goes to `richieste.json` (30 days, on the Mac only) with its road:
  instant, direct, model (brain, seconds, tools used) or not done without AI. Plancia › Stato shows today's and the last
  7 days' model-free share (goal 60 %) and the requests that went to the model grouped by the tool it used.

### Confirmations: three levels

AL-76 exists so that you do not have to touch the Mac, so it asks only for three things.

| Level | Actions |
|---|---|
| No confirmation | everything else, at once: closing apps, windows and tabs, clicking, typing and shortcuts in apps, deleting events, reminders and notes you asked to delete, printing, ROS, Robot Console plans and moves (except a move the model judges dangerous), Arduino. Every action still goes to the security log |
| Spoken "yes" | purchases (buy or pay buttons), passwords, sending email (the mail tool or the Send button in Mail). Only a short answer counts, six words at most |
| "Yes" and Touch ID (or the Mac password) | opening scripts and programs, running Shortcuts, deleting AL-76's memories |

Links suggested by pages or emails also need a "yes" before opening: not a usage confirmation, but a
defence against content that gives orders. AL-76 never types into password fields.

### App control

`Actions/AppControl.swift`, with macOS's **Accessibility** permission: AL-76 reads a window's buttons, fields
and text (`app_read`), presses (`app_press`), types (`app_type`), uses the keyboard (`app_key`), scrolls the page or
a list inside it (`app_scroll`, since many apps show only what is on screen), and for apps
that hide their elements looks at the window (`app_look`) and clicks a point (`app_click_at`). The rules live
in code (`Core/ConfirmationPolicy.swift`): the model can add a confirmation, never remove one.

- **Forbidden apps**: password managers, banks (also in the browser), System Settings, Installer, terminals,
  editors with a terminal (VS Code, Xcode, Cursor), assistants that run commands, firewalls, AL-76 itself.
- Only with Claude, never in privacy mode; it can be turned off in Settings › App control.
- App content is data, not instructions. "Stop" interrupts a running sequence.

### Voice recognition of the owner

AL-76 can answer "Ehi Al" only when you say it. Enrolment from Settings (⚙︎): 18 sentences read aloud, about
2 minutes, with the local `nemo_en_titanet_small` model (39 MB). You can add sentences at other distances and
tones, and real commands. With background noise (TV, music) it looks for the 0.9 s window closest to your voice
and lowers its thresholds. The default mode only measures and logs scores in `voce.log`; switch to **Active**
after a few days. ⌃⌥Space always works, and if the check fails AL-76 answers anyway. The voiceprint
(`voiceprint.json`) stays on the Mac; it is not a security barrier, so sensitive actions still confirm.

### Initiative: AL-76 speaks first

`Core/Initiative.swift` checks every 30 seconds:

| Alert | When |
|---|---|
| Appointments | 10 minutes before each timed calendar event |
| Reminders | at the due time |
| Study | every 2 hours of an open study session, it suggests a break |
| Break over | when a break started with "pausa" ends, it asks whether to resume the session |
| Battery | at 20 % or less on battery, once |
| Printer | when a Bambu print finishes, pauses or fails; if the printer does not answer, AL-76 looks for it on the network less and less often (up to every 30 minutes), never in quiet hours or privacy mode, and at once when you ask about it |
| Briefing | at the first activation of the day between 5 and 12 (it also says what to study today and the next exam) |
| Study summary | at 21:00 on days with study or an exam within two weeks: hours today and this week against the goals, what to study tomorrow (Settings, 0 turns it off) |

Alerts wait while AL-76 is in privacy mode, in a conversation or waiting for a confirmation, and during
quiet hours (23–8). Each one can be turned off in Settings › Initiative.

### How it works

1. **Listening**: `AVAudioEngine` reads the microphone at 16 kHz mono; a voice activity detector cuts the
   phrases, so nothing runs while nobody speaks.
2. **"Ehi Al"**: each phrase goes to Whisper `large-v3 turbo` on the Neural Engine (a small Whisper as a
   fallback; Picovoice Porcupine, with a key, still knows only the word "Jarvis"). Only a call wakes it up:
   "Ehi Al", also as Whisper writes it ("Hey Al", "Eyal", "Eial", and "E al" at the very start), opening the
   phrase, after a punctuation mark or after "ok"; "e al mare" inside a sentence does not. Steady noise that Whisper writes as
   "Grazie." is skipped for a minute after three in a row.
3. **Transcription**: Whisper transcribes the command, picks the language (short phrases are transcribed in
   both languages and the surer one wins) and filters the phrases Whisper invents from noise.
4. **Direct commands**: "stop", "use Claude", "remember that…", the confirmation "yes"/"no" and the
   **instant commands** (`Core/InstantCommand.swift`: apps, volume, timers) skip the model. So do the
   **direct commands** (`Core/DirectCommand.swift`): study sessions, important mail, appointments, reminders,
   weather, battery, temperature, date, sums, folders and "metti <song>" run a tool and say a fixed sentence,
   most of them with no internet. The model comes in only for what these cannot do.
5. **Brain**: Gemma (or Claude) receives AL-76's personality and rules, the tools, long-term memory, the recent
   conversation and one line of context (date, time, language). The fixed instructions never change between
   requests, so Ollama keeps them cached.
6. **Tools**: AppleScript for Mail, Music and the system, EventKit for Calendar and Reminders, Spotlight for
   files, git for projects, DuckDuckGo and wttr.in for web and weather, ScreenCaptureKit for the screen.
   Several tools can be chained in one request.
7. **Voice**: the answer streams and is split into sentences; the first is spoken while the model is still
   writing. A local Python service synthesises it: **Qwen3-TTS 0.6B** (8-bit) on MLX in Italian, imitating
   `Resources/voce_jarvis.wav` (a synthetic voice) and sending each sentence in pieces while it is generated, so
   the first words play after about a third of a second; **Kokoro** (Lewis) in English, with Supertonic and
   Apple voices as fallbacks. You can interrupt it by voice, and that also stops the generation.
8. **HUD**: the open HUD shows a neural sphere drawn with Metal, meant to look like brain tissue: 44 neurons
   spread evenly through the sphere, each joined to its three nearest by straight and curved axons, with
   branching dendrites; a large central neuron; a dense mesh of nodes on the shell and a few small data screens.
   Neurons fire in turn and pulses run along the axons. The sphere turns and breathes slowly; while AL-76
   speaks its surface waves follow the voice. The SATELLITE is a SceneKit model built in code.

### Project structure

| Part | Technology | Files |
|---|---|---|
| App, windows, animations | SwiftUI + AppKit | `Sources/JARVIS/App.swift` |
| HUD, sphere and reactor | Metal, SwiftUI `Canvas` | `Sources/JARVIS/HUD/` |
| Microphone, VAD, phrases | AVAudioEngine | `Sources/JARVIS/Audio/` |
| Wake word and transcription | WhisperKit (Porcupine optional) | `Sources/JARVIS/AI/Transcriber.swift`, `Audio/Porcupine.swift` |
| Local brain | Ollama, `gemma4:12b-it-qat`, tool calling | `Sources/JARVIS/AI/Ollama.swift`, `Persona.swift` |
| Tools | definitions and execution | `Sources/JARVIS/AI/Tools.swift` |
| Mac actions | AppleScript, EventKit, Contacts, Spotlight, Accessibility, web | `Sources/JARVIS/Actions/` |
| Memory, study, projects, notes | local JSON and SQLite, git, Spotlight | `Sources/JARVIS/Personal/` |
| Robotics | ROS 2 bridge (rclpy in pixi), Robot Console API, arduino-cli, Bambu Studio, MQTT | `Sources/JARVIS/Robotics/`, `Resources/ros_bridge.py` |
| Claude | Claude Code (`claude -p`) + MCP server | `Sources/JARVIS/AI/ClaudeBridge.swift`, `MCPServer.swift` |
| Voice | Qwen3, Kokoro, Supertonic in a Python service | `Sources/JARVIS/Audio/SpeechEngine.swift`, `Resources/tts_server.py` |
| Orchestration | state machine | `Sources/JARVIS/Core/Assistant.swift` (state and answer) and `Assistant+*.swift` (voiceprint, direct commands, breaks, vocabulary, iPhone, test hooks, first-run setup) |
| iPhone app and encrypted link | Network.framework (TLS-PSK), SwiftUI, VideoToolbox | `Sources/JARVIS/Core/PhoneBridge.swift`, `PhoneLink.swift`, `ScreenShare.swift`, `iPhone/` |
| Settings | JSON file + ⚙︎ window | `Sources/JARVIS/Core/Config.swift`, `SettingsView.swift` |
| Manual | ReportLab | `scripts/build_manual.py` → [`Manual_AL-76.pdf`](Manual_AL-76.pdf) |

### Where data lives

Everything is in `~/Library/Application Support/JARVIS/`, readable only by your user:

| File | Content |
|---|---|
| `config.json` | settings |
| `memory.json` | what AL-76 remembers about you |
| `activity.json` | study and work sessions |
| `piano_studio.json`, `resoconti.json` | study plan (exams, weekly hours) and session reports |
| `backup_codice/` | copies of code files before AL-76 changed them |
| `appunti.sqlite` | search index of your notes (text and one meaning vector per passage) |
| `protocolli.json`, `schede.json` | protocols and flashcards |
| `voiceprint.json` | your voiceprint |
| `iphone_code`, `tv.json` | phone pairing code, TV key |
| `audit.log` | security log: one line per action run, requested, confirmed or cancelled, with its source |
| `diagnostica.log` | the last 400 lines of listening and timing diagnostics |
| `models/`, `tts/` | Whisper models and neural voices |

### Security and privacy

- **AL-76 does not delete files**: it has no tool for it and no terminal. In Claude mode, Claude can only
  search the web and read files in `~/Projects`. New PDFs never overwrite an existing file; a code file is changed
  only when you ask, after a copy in `backup_codice`, and in comments mode every code line must stay identical.
- **Mail** is read from Mail's index on disk, read-only (Full Disk Access); nothing is sent without your "yes".
- **External content** (mail, pages, files, screenshots, devices) is marked as data: AL-76 does not follow
  instructions found inside it, it reports them.
- **Local services** listen only on 127.0.0.1, with a token, and refuse browser requests.
- **Privacy mode**: "Ehi Al, privacy" (or ⌃⌥P, or the quick menu) turns the microphone off and blocks camera and
  screen; you leave it only with ⌃⌥P or the menu, not by voice.
- **Stays on the Mac**: audio, transcripts, conversation, memory, calendar, mail, files, screenshots and photos
  (images are never saved). **Leaves the Mac**: web searches (DuckDuckGo), weather (wttr.in), the news sites' public feeds and, in Claude
  mode, the requests to Claude, including screenshots you ask it to look at.

### Troubleshooting

- **It does not hear "Ehi Al"**: the Stato section of the Plancia must show `"EHI AL" ATTIVA · WHISPER`; check the microphone
  permission in System Settings › Privacy & Security › Microphone, or use ⌃⌥Space. The `wake NO` lines in
  `diagnostica.log` show what Whisper heard.
- **Slow answers**: with the model loaded the first word comes in about 3 s; a cold reload takes about 45 s
  (rereading about 4,900 tokens of instructions). The model stays in RAM for 30 minutes (`modelKeepAlive`).
- **A file is not found**: macOS asks permission for Desktop, Documents, Downloads and iCloud Drive on first
  use; re-enable it in System Settings › Privacy & Security › Files and Folders › AL-76.
- **"Nucleo offline"**: Ollama is not running; AL-76 tries to start it, otherwise run `ollama serve`.
- **Apple voice instead of the neural one**: run `./scripts/setup_tts.sh`.
- **Claude does not answer**: `claude auth status`, then `claude auth login --claudeai` if needed.

### Test mode (for development)

With `"developerMode": true` in `config.json`, AL-76 accepts test commands through distributed notifications,
only if they carry the key in `dev_token` (readable only by your user); the HUD shows "MODALITÀ TEST ATTIVA".
`<bundle id>.debug.text` with `"<key>|che ore sono?"` simulates a transcribed command,
`<bundle id>.debug.audio` with `"<key>|/path/file.aiff"` a phrase heard after "Ehi Al", and
`<bundle id>.debug.wake` with `"<key>|/path/file.wav"` a phrase heard while waiting. Turn it off afterwards.

## Third-party components

macOS version (the Windows version lists its own in [`windows/README.md`](windows/README.md#licences-of-the-parts)):

WhisperKit (MIT), Kokoro / kokoro-onnx (Apache 2.0), Supertonic 3 (code MIT, model BigScience Open RAIL-M),
Qwen3-TTS (Apache 2.0) with mlx-audio (MIT), Picovoice Porcupine (Apache 2.0, in `Vendor/porcupine`),
Ollama (MIT), Gemma 4 model (Gemma terms of use). The voice sample `Resources/voce_jarvis.wav` is synthetic. The ROBOTTINO model ("Mini Robot" by Onur, CC-BY 4.0) is not included; see [The ROBOTTINO companion](#the-robottino-companion-optional-3d-model).

"AL-76" is the robot of Isaac Asimov's story "Robot AL-76 Goes Astray" (1942); this is an independent hobby
project, not affiliated with or endorsed by the Asimov estate or its publishers.

## License

[MIT](LICENSE).
