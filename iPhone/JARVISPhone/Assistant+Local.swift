import Foundation
import UIKit

/// The autonomous part: the request is understood and answered here, with no Mac. First the fixed commands,
/// the same as on the Mac and with no model; then the brain chosen in the settings. The Mac, when connected,
/// is one more hand for what a phone cannot do (files, mail, its apps, printer, TV, robot).
extension Assistant {
    enum LocalQuestion { case timer, reminder, report(session: String) }
    enum Quick { case say(String), mac, unknown }

    /// The ring round the robottino's waist: how far the study block of 50 minutes is.
    var focusProgress: Double? {
        guard let session = tools.activity.current, session.category == .study, !session.isPaused else { return nil }
        return session.duration.truncatingRemainder(dividingBy: 3000) / 3000
    }

    func setUpLocal() {
        tools.onTimer = { [weak self] label in self?.timerEnded(label) }
        tools.askMac = { [weak self] command in self?.forward(command) ?? false }
        brain.onTool = { [weak self] name in
            self?.test.log("strumento: \(name)")
            self?.state = .acting
        }
    }

    // MARK: A request

    /// `spoken`: it was said aloud, so after a question AL-76 keeps listening.
    func ask(_ said: String, spoken: Bool) {
        cancelLocal(next: true)
        notice = ""
        let command = WakeVerifier.strippingCall(said).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !command.isEmpty else { state = remoteState; return }
        heard = command
        reply = ""
        localBusy = true
        state = .thinking
        test.becameBusy()
        test.log("capito: \(command)")
        localTask = Task { [weak self] in
            await self?.handle(command, spoken: spoken)
        }
    }

    private func handle(_ command: String, spoken: Bool) async {
        tools.currentCommand = command
        // "Apri Safari sul Mac": he says where.
        if command.lowercased().range(of: #"\b(?:sul|dal|al|nel|del) (?:mio )?mac[.!?]?$"#, options: .regularExpression) != nil {
            if forward(command) { return release() }
            return await finish("Il Mac non è collegato.", command, spoken)
        }
        if let answer = await answerToQuestion(command) { return await finish(answer, command, spoken) }
        switch await quick(command) {
        case .say(let text): return await finish(text, command, spoken)
        case .mac:
            if forward(command) { return release() }
            return await finish("Per questo serve il Mac, e adesso non è collegato.", command, spoken)
        case .unknown: break
        }
        guard !Task.isCancelled else { return }
        // "Metti un timer di 5 minuti e che tempo fa?": two fixed commands in one sentence.
        if let parts = KnownCommands.parts(of: command), parts.allSatisfy({ InstantCommand.parse($0) != nil || DirectCommand.parse($0) != nil }) {
            var answers: [String] = []
            for part in parts {
                if case .say(let text) = await quick(part) { answers.append(text) }
            }
            if answers.count == parts.count { return await finish(answers.joined(separator: " "), command, spoken) }
        }
        await think(command, spoken: spoken)
    }

    private func think(_ command: String, spoken: Bool) async {
        let brains = PhoneBrain.order(macConnected: isConnected)
        var problem: String?
        for kind in brains {
            guard !Task.isCancelled else { return }
            if kind == .mac {
                if forward(command) { return release() }
                continue
            }
            do {
                test.log("cervello: \(kind.rawValue)")
                let answer = try await brain.answer(command, with: kind)
                guard !Task.isCancelled else { return }
                if answer == PhoneTools.handedToMac { return release() }
                if let problem { notice = "\(problem) Ho risposto con \(kind.title)." }
                return await finish(answer, command, spoken)
            } catch is HandedToMac {
                return release()
            } catch {
                guard !Task.isCancelled else { return }
                test.log("cervello \(kind.rawValue): \(error)")
                problem = "\(kind.title): \((error as? URLError) != nil ? "non c'è connessione." : error.localizedDescription)"
            }
        }
        if let problem { return await finish(problem, command, spoken) }
        let examples = ["metti un timer di 5 minuti", "che tempo fa domani?", "ricordami di studiare alle 18"]
        let near = KnownCommands.suggestions(for: command).first { DirectCommand.parse($0) != nil || InstantCommand.parse($0) != nil }
        let reason = PhoneBrain.choice == .none ? "L'IA è spenta" : "Non ho un'IA disponibile"
        await finish("\(reason): so fare solo i comandi fissi, per esempio «\(near ?? examples[0])». Si sceglie nelle impostazioni.", command, spoken)
    }

    /// Shows and says the answer, then goes back to waiting or, after a question, to listening.
    private func finish(_ text: String, _ command: String, _ spoken: Bool) async {
        guard !Task.isCancelled else { return }
        brain.note(command, text)
        lastAnswer = text
        reply = text
        test.log("risposta: \(text)")
        if speaks { await say(text) }
        guard !Task.isCancelled else { return }
        release()
        if spoken, text.hasSuffix("?"), !locked { listenAgain() }
    }

    private func release() {
        localBusy = false
        localTask = nil
        if !talking { state = remoteState }
        if remoteState == .idle { test.becameIdle(self) }
    }

    /// True if the Mac is there: from now on state, words and voice come from it.
    private func forward(_ command: String) -> Bool {
        guard isConnected else { return false }
        test.log("al Mac: \(command)")
        sendToMac(command)
        return true
    }

    // MARK: Voice

    func say(_ text: String) async {
        state = .speaking
        var waiting = 0
        for sentence in PhoneVoice.sentences(text) {
            guard let clip = await voice.clip(sentence, like: text), !Task.isCancelled else { break }
            waiting += 1
            test.log("voce: \(String(format: "%.1f", clip.duration)) s a \(clip.sampleRate) Hz")
            audio.play(clip) { waiting -= 1 }
        }
        // Stopping the voice cancels this task: what had not been played is not waited for.
        while waiting > 0, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(60)) }
    }

    func transcribe(_ samples: [Float]) {
        localBusy = true
        state = .transcribing
        localTask = Task { [weak self] in
            guard let self else { return }
            do {
                let text = try await PhoneTranscriber.text(of: samples, hints: self.hints)
                guard !Task.isCancelled else { return }
                self.ask(text, spoken: true)
            } catch {
                guard !Task.isCancelled else { return }
                // The phone cannot write it down: the Mac's Whisper can, if it is there.
                if case PhoneTranscriber.Failure.nothing = error {
                    self.notice = "Non ho capito: riprova."
                } else if self.isConnected {
                    self.sendToMac(samples)
                } else if case PhoneTranscriber.Failure.notAllowed = error {
                    self.notice = "Serve il permesso per il riconoscimento vocale, in Impostazioni › App › AL-76."
                } else {
                    self.notice = "Il riconoscimento vocale non è pronto: controlla che la Dettatura in italiano sia attiva, in Impostazioni › Generali › Tastiera."
                }
                self.release()
            }
        }
    }

    /// Names the recogniser would not expect.
    private var hints: [String] {
        Array(Set(tools.activity.sessions.suffix(60).map(\.name))).prefix(40) + ["promemoria", "flashcard", "Arduino", "ROS 2", "Bambu", "libretto"]
    }

    private func timerEnded(_ label: String) {
        let text = label == "pausa" ? "La pausa è finita: ricominciamo?" : label == "timer" ? "Il timer è scaduto." : "È scaduto il timer \(label)."
        guard !localBusy, !talking, !locked else { notice = text; return }
        localBusy = true
        reply = text
        localTask = Task { [weak self] in
            guard let self else { return }
            self.audio.playChime(loud: true)
            if self.speaks { await self.say(text) }
            guard !Task.isCancelled else { return }
            self.release()
            if label == "pausa" { self.listenAgain() }
        }
    }

    // MARK: Questions left open

    private func answerToQuestion(_ command: String) async -> String? {
        guard let (question, until) = question else { return nil }
        self.question = nil
        guard Date() < until else { return nil }
        let isCommand = InstantCommand.parse(command) != nil || DirectCommand.parse(command) != nil
        switch question {
        case .timer:
            if DirectCommand.isNo(command) { return "Va bene." }
            var length = DirectCommand.clean(command)
            for lead in ["di ", "da ", "per "] where length.hasPrefix(lead) { length.removeFirst(lead.count) }
            guard case .timer(let seconds, let label)? = InstantCommand.parse("metti un timer di " + length) else { return nil }
            return await tools.run("set_timer", ["seconds": seconds, "label": label ?? "timer"]).text
        case .reminder:
            if DirectCommand.isNo(command) { return "Va bene." }
            guard !isCommand else { return nil }
            let said = DirectCommand.clean(command)
            let request = "Ricordami " + (said.hasPrefix("di ") || said.hasPrefix("che ") ? said : "di " + said)
            if case .say(let text) = await quick(request) { return text }
            return await tools.run("create_reminder", ["title": said]).text
        case .report(let session):
            if DirectCommand.isNoReport(command) { return "Va bene, nessun resoconto." }
            guard !isCommand else { return nil }
            _ = await tools.run("save_session_report", ["text": command, "name": session])
            return "Resoconto salvato: lo ricorderò alla prossima sessione."
        }
    }

    // MARK: Fixed commands

    private func quick(_ said: String) async -> Quick {
        // On the phone, where the alarm is a real one, it is the most natural way to ask.
        let command = said.replacingOccurrences(of: #"(?i)^svegliami (?=(?:domani |dopodomani )?(?:alle|all'|a) )"#, with: "metti una sveglia ", options: .regularExpression)
        let plain = DirectCommand.clean(command)
        if DirectCommand.match(plain, "(?:togli|cancella|annulla|elimina|spegni|ferma) (?:la |le |tutte le )?svegli[ae]") != nil { return .say(await tools.run("cancel_alarms").text) }
        if DirectCommand.match(plain, "(?:togli|cancella|annulla|elimina|spegni|ferma) (?:il |i |tutti i )?timer") != nil { return .say(await tools.run("cancel_timer").text) }
        if DirectCommand.match(plain, "quanto manca(?: al timer)?|che timer ho") != nil { return .say(await tools.run("list_timers").text) }
        if let instant = InstantCommand.parse(command) { return await run(instant, command) }
        if let direct = DirectCommand.parse(command) { return await run(direct) }
        return .unknown
    }

    private func onlyMac(_ why: String) -> Quick { isConnected ? .mac : .say(why) }

    private func run(_ instant: InstantCommand, _ command: String) async -> Quick {
        switch instant {
        case .open(let name):
            if let opened = await tools.openApp(name) { return .say(opened) }
            return onlyMac("Non riesco ad aprire \(name) da qui.")
        case .close: return onlyMac("iOS non permette di chiudere le altre app.")
        case .setVolume, .changeVolume, .mute: return onlyMac("iOS non lascia cambiare il volume alle app: usa i tasti laterali.")
        case .timer(let seconds, let label):
            _ = await tools.run("set_timer", ["seconds": seconds, "label": label ?? "timer"])
            return .say("Timer di \(InstantCommand.spoken(seconds: seconds, italian: true))\(label.map { " per \($0)" } ?? "") avviato.")
        case .printerStatus, .filament, .tv, .closeAll, .minimize, .minimizeWindow, .robotPin:
            return onlyMac("Per questo serve il Mac, e adesso non è collegato.")
        case .time: return .say(InstantCommand.spokenTime(Date(), italian: true))
        case .music(let action):
            // "Pausa" alone during a session is a break, not the music.
            if action == .pause, let session = tools.activity.current, !session.isPaused, !command.lowercased().contains("music") {
                _ = await tools.run("pause_activity", ["minutes": 10])
                return .say("Pausa di dieci minuti: ti avviso quando è finita.")
            }
            return .say(await tools.run("music", ["action": action.rawValue]).text)
        case .artificialIntelligence(let on):
            PhoneBrain.choice = on ? .automatic : .none
            return .say(on ? "IA riattivata." : "IA spenta: rispondo solo ai comandi fissi.")
        case .repeatLast: return .say(lastAnswer.isEmpty ? "Non ho ancora detto nulla." : lastAnswer)
        case .smallTalk(let talk): return .say(Self.smallTalk(talk))
        }
    }

    private static func smallTalk(_ talk: InstantCommand.Talk) -> String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch talk {
        case .greeting: return hour >= 18 ? "Buonasera! Dimmi pure." : hour >= 5 && hour < 13 ? "Buongiorno! Dimmi pure." : "Ciao! Dimmi pure."
        case .howAreYou: return "Bene, grazie: tutti i sistemi funzionano. Cosa facciamo?"
        case .whoAreYou: return "Sono AL-76, il tuo assistente: qui sul telefono seguo studio, agenda, promemoria, notizie e meteo, anche senza il Mac."
        case .hearMe: return "Sì, ti sento."
        case .whatCanYouDo:
            return "Agenda, promemoria, timer e sveglie, meteo, notizie, ricerche, sessioni e piano di studio, schede di ripasso, lezioni, musica, indicazioni, messaggi e chiamate. Con il Mac collegato anche file, mail, stampante e TV."
        }
    }

    private func run(_ direct: DirectCommand) async -> Quick {
        func tool(_ name: String, _ arguments: [String: Any] = [:]) async -> String { await tools.run(name, arguments).text }
        let activity = tools.activity
        /// A big model tells news and briefing better; Apple's small one and no model do not.
        let cloud = PhoneBrain.order(macConnected: isConnected).first.map(BrainKind.cloud.contains) ?? false
        let result: String
        switch direct {
        case .startSession(let name, let category): result = await tool("start_activity", ["name": name, "category": category])
        case .stopSession:
            let open = activity.current?.name
            result = await tool("stop_activity")
            if let open, result.contains(ActivityTracker.reportRequest) { question = (.report(session: open), Date().addingTimeInterval(90)) }
        case .deleteSession(let name): result = await tool("delete_activity", name.map { ["name": $0] } ?? [:])
        case .deleteCurrentSession:
            guard let open = activity.current?.name else { return .say("Non c'è nessuna sessione in corso.") }
            result = await tool("delete_activity", ["name": open])
        case .pauseSession(let minutes): result = await tool("pause_activity", ["minutes": minutes])
        case .resumeSession: result = await tool("resume_activity")
        case .startEarlier(let name, let minutes): result = await tool("start_activity", ["name": name, "category": "study", "started_minutes_ago": minutes])
        case .logStudy(let name, let minutes, let end):
            var arguments: [String: Any] = ["name": name, "category": "study", "minutes": minutes]
            if let end { arguments["end_time"] = end.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(Locale(identifier: "it_IT"))) }
            result = await tool("log_activity", arguments)
        case .report(let text, let stopping):
            guard let session = activity.current?.name ?? (stopping ? nil : activity.sessions.last?.name) else { return .say("Non c'è nessuna sessione in corso.") }
            let stopped = stopping ? (await tool("stop_activity")).components(separatedBy: " Now ask").first! + " " : ""
            _ = await tool("save_session_report", ["text": text, "name": session])
            return .say("\(stopped)Resoconto di \(session) salvato.")
        case .studyReport(let period): result = await tool("activity_report", ["period": period, "category": "study"])
        case .studyPlan, .studyOf: result = await tool("study_plan")
        case .studyGoal(let subject, let hours): result = await tool("set_study_plan", ["subject": subject, "weekly_hours": hours])
        case .events(let tomorrow):
            let day = Calendar.current.date(byAdding: .day, value: tomorrow ? 1 : 0, to: Date()) ?? Date()
            result = await tool("list_events", ["start_date": String(PhoneTools.iso(day).prefix(10)), "days": 1])
        case .reminders: result = await tool("list_reminders")
        case .completeReminder(let title): result = await tool("complete_reminder", ["title": title])
        case .reminder(let title, let due):
            result = await tool("create_reminder", due.map { ["title": title, "due": PhoneTools.iso($0)] } ?? ["title": title])
        case .event(let title, let start): result = await tool("create_event", ["title": title, "start": PhoneTools.iso(start)])
        case .askTimer:
            question = (.timer, Date().addingTimeInterval(60))
            return .say("Per quanto tempo?")
        case .askReminder:
            question = (.reminder, Date().addingTimeInterval(90))
            return .say("Cosa ti ricordo, e quando?")
        case .alarm(let date): result = await tool("set_alarm", ["time": PhoneTools.iso(date)])
        case .lessons(let offset, let days):
            if UniversityClient.server.isEmpty, isConnected { return .mac }
            let day = Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date()
            result = await tool("university", ["action": "agenda", "from": String(PhoneTools.iso(day).prefix(10)), "days": days])
        case .weather(let place, _): result = await tool("get_weather", place.isEmpty ? [:] : ["location": place])
        case .music(let query): result = await tool("music", ["action": "play", "query": query])
        case .battery: return .say(PhoneTools.battery())
        case .date: return .say(DirectCommand.spokenDate())
        case .math(let expression): return .say(DirectCommand.compute(expression).map { "Fa \($0)." } ?? "Questo calcolo non si può fare.")
        case .news(let request):
            guard !cloud else { return .unknown }
            result = await tool("news", request == .more ? ["more": true] : request == .recap ? ["recap": true] : [:])
        case .briefing:
            guard !cloud else { return .unknown }
            return .say(await fixedBriefing())
        case .temperature: return onlyMac("Da qui non posso leggere la temperatura: iOS non la dà alle app.")
        case .booklet, .recordExam: return onlyMac("Il libretto sta sul Mac, e adesso non è collegato.")
        case .mail, .mailCount: return onlyMac("iOS non lascia leggere la posta alle altre app: per quella serve il Mac collegato.")
        case .folder, .openFolder, .openFile, .findFiles, .closeFinderWindows, .startDictation, .continueDictation, .runningApps, .sleepDisplay, .darkMode:
            return onlyMac("Per questo serve il Mac, e adesso non è collegato.")
        }
        return .say(DirectCommand.spoken(direct, result: result))
    }

    /// The morning briefing with no model.
    private func fixedBriefing() async -> String {
        let hour = Calendar.current.component(.hour, from: Date())
        var parts = [(hour < 13 ? "Buongiorno. " : hour < 18 ? "Buon pomeriggio. " : "Buonasera. ") + DirectCommand.spokenDate()]
        let weather = DirectCommand.spoken(.weather(place: "", tomorrow: false), result: await tools.run("get_weather").text)
        if weather.hasPrefix("Meteo") { parts.append(weather) }
        parts.append(DirectCommand.spoken(.events(tomorrow: false), result: await tools.run("list_events", ["days": 1]).text))
        parts.append(DirectCommand.spoken(.reminders, result: await tools.run("list_reminders").text))
        let study = tools.studyPlan.briefingLine()
        if study != "nessun piano di studio" { parts.append(study.prefix(1).uppercased() + study.dropFirst()) }
        return parts.joined(separator: " ")
    }
}
