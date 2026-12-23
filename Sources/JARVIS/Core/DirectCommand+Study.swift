import Foundation

/// Study sentences richer than "avvia una sessione", an alarm, a search for files (1.30.92): the ones that
/// from 27 November to 14 December went to Gemini and took 5 to 137 seconds each. Longer than the 14 words
/// of the other commands, so they are tried first. As elsewhere the whole sentence counts: what does not
/// fit exactly goes to the model.
extension DirectCommand {
    private static let hour = #"(\d{1,2})(?:[:.](\d{2})| e (\d{1,2}|mezza|mezzo|un quarto|tre quarti))?"#
    private static let ago = #"(?:circa )?(?:mezz'ora|mezzora|un'ora e mezza|un ora e mezza|un'ora|un ora|un quarto d'ora|tre quarti d'ora|(?:\d+|due|tre|quattro|cinque|dieci|quindici|venti|trenta|quaranta) (?:ore|minuti)(?: e mezza)?) fa"#
    private static let length = #"mezz'ora|mezzora|un'ora e mezza|un ora e mezza|un'ora|un ora|un quarto d'ora|tre quarti d'ora|(?:\d+|due|tre|quattro|cinque|dieci|quindici|venti|trenta|quaranta|quarantacinque|cinquanta) (?:ore|minuti)(?: e mezza| e mezzo)?"#

    static func studyDetails(_ raw: String, now: Date = Date()) -> DirectCommand? {
        if let report = report(raw) { return report }
        var text = clean(raw)
        guard (2...26).contains(text.split(separator: " ").count) else { return nil }
        // "Ci ho ripensato, interrompi la sessione": the opening says nothing.
        text = text.replacingOccurrences(of: #"^(?:ci ho ripensato|ho cambiato idea) "#, with: "", options: .regularExpression)
        return stopOrDelete(text) ?? startedEarlier(text, now: now) ?? alreadyDone(text, now: now) ?? goal(text)
    }

    // MARK: Report

    /// "Nel resoconto scrivi …", "interrompi lo studio di elettrotecnica, nel resoconto scrivi …": the words
    /// after are kept as he said them, commas and capitals included.
    private static func report(_ raw: String) -> DirectCommand? {
        let said = WakeVerifier.strippingCall(raw.replacingOccurrences(of: "’", with: "'")).trimmingCharacters(in: .whitespacesAndNewlines)
        let stop = #"(?:(?:interrompi|ferma|chiudi|termina|finisci|concludi) (?:lo studio|la sessione|la sezione)(?: (?:di|del|della) [^,]{2,40}?)?,? (?:e )?)?"#
        let write = #"(?:(?:nel|sul) (?:resoconto|report) (?:scrivi|metti|annota|segna)|(?:scrivi|metti|annota|segna) (?:nel|sul) (?:resoconto|report))(?: che)?[:,]? "#
        guard let regex = try? NSRegularExpression(pattern: "^(\(stop))\(write)(.+)$", options: [.caseInsensitive, .dotMatchesLineSeparators]),
              let found = regex.firstMatch(in: said, range: NSRange(said.startIndex..., in: said)),
              let before = Range(found.range(at: 1), in: said), let words = Range(found.range(at: 2), in: said) else { return nil }
        let text = said[words].trimmingCharacters(in: .whitespacesAndNewlines)
        // "Nel resoconto non scrivere niente" never gets here; "nel resoconto scrivi niente" does.
        guard text.count >= 3, !isNoReport(text) else { return nil }
        return .report(text: text, stopping: !said[before].isEmpty)
    }

    // MARK: The session in progress

    private static func stopOrDelete(_ text: String) -> DirectCommand? {
        let end = "(?:interrompi|ferma|chiudi|termina|stoppa)", cut = "(?:elimina|cancella|rimuovi)"
        let which = "(?: in corso| corrente| attuale| (?:di|del|della) [^ ]+(?: [^ ]+){0,3})?"
        if match(text, "\(end) ed? \(cut)(?: la| questa) (?:sessione|sezione)\(which)") != nil
            || match(text, "\(end)(?: la| questa) (?:sessione|sezione)\(which) ed? (?:eliminala|cancellala|rimuovila)") != nil
            || match(text, "\(cut) (?:la sessione|la sezione) (?:in corso|corrente|attuale)") != nil {
            return .deleteCurrentSession
        }
        if match(text, "\(end) (?:la|questa) (?:sessione|sezione)") != nil { return .stopSession }
        if match(text, "(?:ricomincio|riprendo) (?:a studiare|lo studio|la sessione)") != nil { return .resumeSession }
        return nil
    }

    // MARK: Begun earlier, or already done

    /// "Ho iniziato a studiare elettrotecnica un'ora fa (, avvia la sessione…)", "ho iniziato a studiare
    /// mezz'ora fa storia moderna", "ho iniziato a studiare fisica alle 15 e 20".
    private static func startedEarlier(_ text: String, now: Date) -> DirectCommand? {
        let began = "ho (?:iniziato|cominciato|incominciato) a studiare"
        let tail = "(?: (?:e )?(?:avvia|aggiungi|registra|segna|inizia|crea|fai partire)(?: .*)?)?"
        let name: String, when: String
        if let m = match(text, "\(began) (\(ago)) (.+?)\(tail)") { when = m[1]; name = m[2] }
        else if let m = match(text, "\(began) (.+?) (\(ago)|(?:alle|dalle) \(hour))\(tail)") { name = m[1]; when = m[2].replacingOccurrences(of: "dalle ", with: "alle ") }
        else { return nil }
        guard subject(name), let start = pastTime(when, now: now) else { return nil }
        let minutes = Int((now.timeIntervalSince(start) / 60).rounded())
        return (1...600).contains(minutes) ? .startEarlier(name: title(name), minutesAgo: minutes) : nil
    }

    /// "Aggiungi mezz'ora di studio di meccanica (fatta oggi dalle 10:25 ad adesso)", "registra una sessione
    /// di studio di fisica iniziata alle 11 e 20 e finita alle 12 e 20". Today only: other days to the model.
    private static func alreadyDone(_ text: String, now: Date) -> DirectCommand? {
        let add = "(?:registra|aggiungi|segna)(?:mi)?"
        let range = "(?:alle|dalle) \(hour) (?:e )?(?:(?:finita|terminata) )?(?:(?:fino )?(?:alle|ad|a) )?(?:\(hour)|adesso|ora)"
        if let m = match(text, "\(add) (\(length)) di (?:studio|sessione)(?: di| per| su)? (.+?)(?: fatt[ao])?(?: oggi)?(?: adesso| ora)?( \(range))?"), subject(m[2]) {
            if !m[3].isEmpty { return finished(title(m[2]), from: Array(m[4...9]), now: now) }
            guard let minutes = minutes(m[1]) else { return nil }
            return .logStudy(name: title(m[2]), minutes: minutes, end: nil)
        }
        let session = "(?:che )?(?:ho (?:iniziato|fatto|cominciato) )?(?:una )?(?:sessione|sezione)(?: di studio)? (?:di|su|per)"
        if let m = match(text, "\(add) \(session) (.+?)(?: oggi)?(?: iniziata| cominciata)? \(range)"), subject(m[1]) {
            return finished(title(m[1]), from: Array(m[2...7]), now: now)
        }
        return nil
    }

    /// The six groups of "dalle <hour> alle <hour>"; empty second half = now.
    private static func finished(_ name: String, from groups: [String], now: Date) -> DirectCommand? {
        func moment(_ g: ArraySlice<String>) -> Date? {
            let g = Array(g)
            guard !g[0].isEmpty else { return now }
            let minute = !g[1].isEmpty ? " e " + g[1] : g[2].isEmpty ? "" : " e " + g[2]
            // Of "alle 3" the latest past one: at five in the afternoon, 15:00.
            guard let date = pastTime("alle " + g[0] + minute, now: now), Calendar.current.isDate(date, inSameDayAs: now) else { return nil }
            return date
        }
        guard let end = moment(groups[3...5]), var start = moment(groups[0...2]) else { return nil }
        // "Dalle 9 alle 11" said at 22: 9 would be read as 21:00, after the end.
        if start >= end { start = start.addingTimeInterval(-12 * 3600) }
        let minutes = Int((end.timeIntervalSince(start) / 60).rounded())
        guard (1...600).contains(minutes), Calendar.current.isDate(start, inSameDayAs: now) else { return nil }
        return .logStudy(name: name, minutes: minutes, end: end)
    }

    private static func minutes(_ said: String) -> Int? {
        let fixed = ["mezz'ora": 30, "mezzora": 30, "un'ora": 60, "un ora": 60, "un'ora e mezza": 90, "un ora e mezza": 90, "un quarto d'ora": 15, "tre quarti d'ora": 45]
        if let value = fixed[said] { return value }
        let words = said.split(separator: " ").map(String.init)
        guard words.count >= 2, let n = number(words[0]) else { return nil }
        return n * (words[1] == "ore" ? 60 : 1) + (said.contains(" e mezz") ? (words[1] == "ore" ? 30 : 0) : 0)
    }

    /// A subject is a few words, with no day or time left inside: otherwise something was not understood.
    private static func subject(_ name: String) -> Bool {
        let words = name.split(separator: " ").map(String.init)
        let strange: Set<String> = ["ieri", "domani", "alle", "dalle", "fa", "lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato", "domenica", "sessione", "che", "non"]
        return (1...5).contains(words.count) && !words.contains(where: strange.contains)
    }

    // MARK: Goals

    /// "Aggiungi elettrotecnica al piano di studio con un obiettivo di 10 ore".
    private static func goal(_ text: String) -> DirectCommand? {
        let week = "(?: (?:a|alla|per|ogni) settimana| settimanali)?"
        let n = #"(\d{1,2}|due|tre|quattro|cinque|sei|sette|otto|nove|dieci|dodici|quindici|venti) ore"#
        let m = match(text, "(?:aggiungi|metti|inserisci) (.+?) (?:al|nel|nei|agli|tra gli) (?:mio )?(?:tracciamento|piano|obb?iettivi|esami)(?: .*?)? (?:con|di) (?:un |l')?obb?iettivo (?:di |da )?\(n)\(week)")
            ?? match(text, "(?:voglio|vorrei|devo) studiare (.+?)(?: per)? \(n) (?:a|alla|per|ogni) settimana")
        guard let m, subject(m[1]), let hours = number(m[2]), (1...60).contains(hours) else { return nil }
        return .studyGoal(subject: title(m[1]), hours: hours)
    }

    /// The study plan's lines about one subject, for "come va lo studio di fisica?".
    static func planLines(_ plan: String, about subject: String) -> String {
        let lines = plan.components(separatedBy: "\n").filter { $0.hasPrefix("- ") }.map { String($0.dropFirst(2)) }
        let found = lines.filter { StudyPlan.matches($0.components(separatedBy: ":").first ?? "", subject) }
        return found.isEmpty ? "\(subject) non è nel piano di studio. Per aggiungerla: «aggiungi \(subject) al piano di studio con un obiettivo di 10 ore»."
            : found.map { $0 + "." }.joined(separator: " ")
    }

    // MARK: Alarm

    /// "Mettimi una sveglia per le 7.20 (di mattina)", "sveglia domani alle 8".
    static func alarm(_ text: String, now: Date = Date()) -> DirectCommand? {
        guard let m = match(text, "(?:(?:metti|mettimi|imposta|impostami|punta|puntami|crea) )?(?:una |la )?sveglia (.+)"),
              let moment = When.moment(m[1], now: now), moment.hasTime else { return nil }
        var date = moment.date
        // Every word must belong to the time: "sveglia il robot alle 7" is something else.
        let time = #"(?:per |alle |all'|a |ore |le |di |della |domani |domattina |dopodomani |oggi |stasera |mattina |sera |pomeriggio |e |mezza |un quarto |una |\d{1,2}(?:[:.]\d{2})? |tra |fra |minuti |un'ora |ora )+"#
        guard match(m[1] + " ", time) != nil else { return nil }
        // Said in the afternoon, "alle 7" is the next morning: an alarm is for waking up.
        let evening = ["sera", "pomeriggio", "tra ", "fra "].contains(where: m[1].contains)
        if !evening, let said = match(m[1], #".*?(\d{1,2}).*"#).flatMap({ Int($0[1]) }), said < 12,
           Calendar.current.component(.hour, from: date) == said + 12 { date = date.addingTimeInterval(12 * 3600) }
        return .alarm(date)
    }

    static func spokenAlarm(_ date: Date, now: Date = Date()) -> String {
        let day = Calendar.current.isDate(date, inSameDayAs: now) ? "oggi" : Calendar.current.isDateInTomorrow(date) ? "domani"
            : "il " + date.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "it_IT")))
        return "\(day) alle " + date.formatted(.dateTime.hour().minute().locale(Locale(identifier: "it_IT")))
    }

    // MARK: Files

    /// "Trova i PDF dei miei appunti di fisica": the names, without opening anything.
    static func findFiles(_ text: String) -> DirectCommand? {
        guard let m = match(text, "(?:trova|trovami|cerca|cercami)(?: i| il| gli| le| la| un| tutti i)? ?(pdf|file|documenti|documento|slide|presentazione|presentazioni) (?:(?:di|del|dei|dell'|della|delle|su|sul|sulla|con) ?)?(?:mi\\w+ )?(.+)"),
              (1...5).contains(m[2].split(separator: " ").count), !["internet", "web", "google", "dentro"].contains(where: m[2].contains) else { return nil }
        return .findFiles(query: m[2], kind: m[1] == "pdf" ? "pdf" : ["slide", "presentazione", "presentazioni"].contains(m[1]) ? "slide" : "")
    }
}
