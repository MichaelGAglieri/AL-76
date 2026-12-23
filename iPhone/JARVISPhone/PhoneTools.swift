import AlarmKit
import AVFoundation
import Contacts
import CoreLocation
import MediaPlayer
import SwiftUI
import UIKit
import UserNotifications

/// A tool as every brain needs it: name, what it is for, its arguments.
struct PhoneTool {
    enum Kind: String { case string, integer, number, boolean }
    struct Argument {
        let name: String
        let kind: Kind
        let about: String
        var choices: [String]? = nil
        var required = false
    }

    let name: String
    let about: String
    var arguments: [Argument] = []
    /// Words that make the tool likely: Apple's small model only receives the tools that fit the request.
    var words: [String] = []

    /// JSON schema, the same for Claude, OpenAI and Gemini.
    var schema: [String: Any] {
        var properties: [String: Any] = [:]
        for a in arguments {
            var p: [String: Any] = ["type": a.kind.rawValue, "description": a.about]
            if let choices = a.choices { p["enum"] = choices }
            properties[a.name] = p
        }
        return ["type": "object", "properties": properties, "required": arguments.filter(\.required).map(\.name)]
    }
}

struct PhoneToolResult {
    var text: String
    /// A photo for the brains that can see.
    var jpeg: Data? = nil
}

/// What AL-76 does by itself on the iPhone and the iPad, without the Mac. Study, memory, calendar, news, web
/// and university are the same files as on the Mac; the rest is iOS.
@MainActor
final class PhoneTools {
    let calendar = CalendarActions()
    let memory = MemoryStore()
    let activity = ActivityTracker()
    let flashcards = Flashcards()
    lazy var studyPlan = StudyPlan(activity: activity)
    private let camera = PhoneCamera()
    private let place = PhonePlace()

    /// The request being answered, in the user's own words: addresses and Shortcuts are checked against it.
    var currentCommand = ""
    private var trustedHosts: Set<String> = []
    /// A timer or a break ended while the app was open.
    var onTimer: ((String) -> Void)?
    /// Sends the user's own sentence to the Mac; nil when the Mac is not connected.
    var askMac: ((String) -> Bool)?

    private struct PhoneTimer {
        let label: String
        let fire: Date
        let task: Task<Void, Never>
    }
    private var timers: [UUID: PhoneTimer] = [:]
    private var breakTimer: UUID?

    // MARK: Definitions

    private static func s(_ name: String, _ about: String, _ required: Bool = false, _ choices: [String]? = nil) -> PhoneTool.Argument {
        .init(name: name, kind: .string, about: about, choices: choices, required: required)
    }
    private static func n(_ name: String, _ about: String, _ required: Bool = false) -> PhoneTool.Argument {
        .init(name: name, kind: .integer, about: about, required: required)
    }
    private static func b(_ name: String, _ about: String, _ required: Bool = false) -> PhoneTool.Argument {
        .init(name: name, kind: .boolean, about: about, required: required)
    }

    static let all: [PhoneTool] = [
        PhoneTool(name: "list_events", about: "Appointments in the calendar, from start_date for some days.",
                  arguments: [s("start_date", "First day, YYYY-MM-DD; default today"), n("days", "How many days, default 1")],
                  words: ["calendario", "appuntament", "impegn", "evento", "eventi", "agenda", "riunione", "calendar"]),
        PhoneTool(name: "create_event", about: "Add an appointment to the calendar.",
                  arguments: [s("title", "Title", true), s("start", "Start, YYYY-MM-DDTHH:MM", true), s("end", "End, YYYY-MM-DDTHH:MM"), s("location", "Place"), s("notes", "Notes")],
                  words: ["calendario", "appuntament", "impegn", "evento", "riunione", "segna", "aggiungi"]),
        PhoneTool(name: "delete_event", about: "Remove an appointment, only when he asks.",
                  arguments: [s("title", "Words of the title", true), s("date", "Day, YYYY-MM-DD")], words: ["elimina", "cancella", "togli", "annulla"]),
        PhoneTool(name: "list_reminders", about: "Reminders still to do.", words: ["promemoria", "ricord", "da fare"]),
        PhoneTool(name: "create_reminder", about: "Create a reminder.",
                  arguments: [s("title", "What to remember", true), s("due", "When, YYYY-MM-DDTHH:MM"), s("notes", "Notes")], words: ["promemoria", "ricord", "segna"]),
        PhoneTool(name: "complete_reminder", about: "Mark a reminder as done.", arguments: [s("title", "Words of the title", true)], words: ["promemoria", "completa", "fatto"]),
        PhoneTool(name: "delete_reminder", about: "Delete a reminder, only when he asks.", arguments: [s("title", "Words of the title", true)], words: ["promemoria"]),
        PhoneTool(name: "get_weather", about: "Weather now and for three days.", arguments: [s("location", "City, only if he named it")],
                  words: ["meteo", "tempo fa", "piove", "pioggia", "temperatura", "caldo", "freddo", "ombrello"]),
        PhoneTool(name: "web_search", about: "Search the web, for current facts or anything you are not sure about.", arguments: [s("query", "What to search", true)],
                  words: ["cerca", "chi è", "chi ha", "quanto costa", "quando", "prezzo", "ultim", "internet", "web"]),
        PhoneTool(name: "read_webpage", about: "Read a page that came out of web_search or that he named.", arguments: [s("url", "Address", true)], words: ["pagina", "sito", "articolo", "leggi"]),
        PhoneTool(name: "news", about: "Today's news on robotics, AI and technology. Say 3 or 4, one sentence each, with the source; never add details from memory.",
                  arguments: [s("topic", "Optional keywords, Italian and English"), b("more", "true for other news, not said yet"), b("recap", "true for the news already given today")],
                  words: ["notizi", "novità", "news"]),
        PhoneTool(name: "news_detail", about: "More about a news item already given.", arguments: [s("about", "Name or words of the item", true)], words: ["dettagl", "approfond", "notizi"]),
        PhoneTool(name: "set_timer", about: "Start a timer.", arguments: [n("seconds", "Length in seconds", true), s("label", "Name")], words: ["timer", "minuti"]),
        PhoneTool(name: "list_timers", about: "Timers running.", words: ["timer"]),
        PhoneTool(name: "cancel_timer", about: "Cancel timers.", arguments: [s("label", "Which one; default all")], words: ["timer"]),
        PhoneTool(name: "set_alarm", about: "Set a real alarm of the phone, that rings even in silent mode.",
                  arguments: [s("time", "YYYY-MM-DDTHH:MM", true), s("label", "Name")], words: ["sveglia", "svegli", "allarme"]),
        PhoneTool(name: "cancel_alarms", about: "Cancel the alarms set by AL-76.", words: ["sveglia", "sveglie"]),
        PhoneTool(name: "start_activity", about: "Start tracking a study session or work on a project. School subjects are category study.",
                  arguments: [s("name", "Subject or project", true), s("category", "Kind", true, ["study", "project", "other"]), n("started_minutes_ago", "It really began this many minutes ago")],
                  words: ["studi", "sessione", "inizio", "lavor"]),
        PhoneTool(name: "stop_activity", about: "End the session in progress (not for a break).", words: ["sessione", "finito", "smetto", "studi"]),
        PhoneTool(name: "pause_activity", about: "Break from the session in progress.", arguments: [n("minutes", "Default 10")], words: ["pausa"]),
        PhoneTool(name: "resume_activity", about: "Resume the paused session.", words: ["riprend", "ricominc"]),
        PhoneTool(name: "log_activity", about: "Record a session already done.",
                  arguments: [s("name", "Subject or project", true), s("category", "Kind", true, ["study", "project", "other"]), n("minutes", "Length", true), s("end_time", "HH:MM"), s("day", "today, yesterday or YYYY-MM-DD")],
                  words: ["ho studiato", "registra", "sessione"]),
        PhoneTool(name: "delete_activity", about: "Delete a session recorded by mistake.", arguments: [s("name", "Which; default the last")], words: ["sessione"]),
        PhoneTool(name: "save_session_report", about: "Save where he got to in a session, in his words.", arguments: [s("text", "The report", true), s("name", "Session; default the last")], words: ["resoconto"]),
        PhoneTool(name: "activity_report", about: "Time spent studying or working.",
                  arguments: [s("period", "Period", true, ["today", "yesterday", "week", "month", "all"]), s("category", "Kind", false, ["study", "project", "other"])], words: ["quanto ho", "ore di studio", "studiato"]),
        PhoneTool(name: "set_study_plan", about: "Exam date and weekly study hours of a subject.",
                  arguments: [s("subject", "Subject", true), s("exam_date", "YYYY-MM-DD"), n("weekly_hours", "Hours per week")], words: ["esame", "ore a settimana", "piano"]),
        PhoneTool(name: "remove_study_subject", about: "Remove a subject from the plan, only when he asks.", arguments: [s("subject", "Subject", true)], words: ["piano"]),
        PhoneTool(name: "study_plan", about: "The study plan: hours against the goals, days to the exams, what to study today.", words: ["piano", "esame", "cosa studio", "studio"]),
        PhoneTool(name: "save_flashcards", about: "Save study flashcards.", arguments: [s("topic", "Subject", true), s("cards", "JSON array of {question, answer, source}", true)], words: ["sched", "flashcard", "ripass"]),
        PhoneTool(name: "review_flashcards", about: "Flashcards due today: ask one at a time without the answer, then grade_flashcard.", arguments: [s("topic", "Subject"), n("limit", "Default 10")], words: ["sched", "ripass", "interroga"]),
        PhoneTool(name: "grade_flashcard", about: "Record if he answered a flashcard correctly.", arguments: [n("id", "Card number", true), b("correct", "true if right", true)], words: ["sched", "ripass"]),
        PhoneTool(name: "flashcards_summary", about: "How many flashcards there are and how many are due.", words: ["sched"]),
        PhoneTool(name: "remember", about: "Keep a lasting fact about him (preferences, people, deadlines).", arguments: [s("fact", "The fact", true)], words: ["ricordati che", "tieni a mente", "memorizza"]),
        PhoneTool(name: "forget", about: "Forget the facts that contain some words, only when he asks.", arguments: [s("query", "Words", true)], words: ["dimentica"]),
        PhoneTool(name: "list_memories", about: "What you remember about him.", words: ["cosa ricordi", "cosa sai di me"]),
        PhoneTool(name: "university", about: "His university, read only: lessons, messages, results waiting, attendance, profile.",
                  arguments: [s("action", "What", true, ["agenda", "lezioni_iscritte", "presenze", "esiti_da_accettare", "messaggi", "profilo"]), s("from", "agenda: first day, YYYY-MM-DD"), n("days", "agenda: how many days")],
                  words: ["lezion", "universit", "aula", "esiti", "matricola", "iscritt"]),
        PhoneTool(name: "music", about: "Music on the phone: the library and what is playing.",
                  arguments: [s("action", "What", true, ["play", "pause", "next", "previous", "status"]), s("query", "Song, artist or album, with play")], words: ["musica", "canzone", "brano", "metti", "suona", "album"]),
        PhoneTool(name: "open_app", about: "Open an app on this phone.", arguments: [s("name", "App name", true)], words: ["apri", "app", "avvia"]),
        PhoneTool(name: "open_url", about: "Open in Safari a page he named or that came out of web_search.", arguments: [s("url", "Address", true)], words: ["apri", "sito", "pagina"]),
        PhoneTool(name: "directions", about: "Open Maps with the way to a place.", arguments: [s("destination", "Place or address", true), s("mode", "How", false, ["car", "walk", "transit"])], words: ["strada", "portami", "indicazioni", "come arrivo", "mappa", "navig"]),
        PhoneTool(name: "compose_message", about: "Prepare a message or an email: it opens ready to send and he presses send.",
                  arguments: [s("kind", "Which", true, ["sms", "email", "whatsapp"]), s("to", "Contact name, number or address", true), s("text", "Text", true), s("subject", "Email subject")], words: ["messaggio", "scrivi a", "manda", "mail", "email", "whatsapp", "sms"]),
        PhoneTool(name: "call", about: "Call a contact: iOS asks him to confirm.", arguments: [s("to", "Contact name or number", true)], words: ["chiama", "telefona"]),
        PhoneTool(name: "run_shortcut", about: "Run one of his Apple Shortcuts, named by him.", arguments: [s("name", "Exact name", true), s("input", "Text to pass")], words: ["comando rapido", "shortcut", "scorciatoia"]),
        PhoneTool(name: "flashlight", about: "Turn the torch on or off.", arguments: [b("on", "true to turn on", true)], words: ["torcia", "luce"]),
        PhoneTool(name: "battery", about: "Battery level of this device.", words: ["batteria", "carica"]),
        PhoneTool(name: "look_at_camera", about: "Take a photo to look at something he shows you.", arguments: [s("question", "What he wants to know")], words: ["guarda", "cosa vedi", "foto", "cos'è questo", "fotocamera", "inquadra"]),
        PhoneTool(name: "daily_briefing", about: "Weather, appointments, reminders, study and news for the day.", words: ["briefing", "buongiorno", "riassunto della giornata"]),
        PhoneTool(name: "ask_mac", about: "Pass his request, as he said it, to AL-76 on his Mac: files, mail, the Mac's apps and screen, 3D printer, TV, robot arm, Arduino. Only for things this phone cannot do.",
                  words: ["mac", "computer", "file", "stampante", "stampa", "televisione", "robot", "arduino", "posta"]),
    ]

    /// The few tools that fit the request, most likely first.
    static func relevant(to request: String, limit: Int = 5) -> [PhoneTool] {
        let text = request.lowercased()
        return all.map { tool in (tool, tool.words.filter(text.contains).count) }
            .filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }.prefix(limit).map(\.0)
    }

    // MARK: Running

    func run(_ name: String, _ a: [String: Any] = [:]) async -> PhoneToolResult {
        if name == "look_at_camera" { return await look(question: a.string("question")) }
        return PhoneToolResult(text: await answer(name, a))
    }

    private func answer(_ name: String, _ a: [String: Any]) async -> String {
        switch name {
        case "list_events": return Security.external("calendario", await calendar.listEvents(a))
        case "create_event": return await calendar.createEvent(a)
        case "delete_event": return await done(await calendar.prepareDeleteEvent(a))
        case "list_reminders": return Security.external("promemoria", await calendar.listReminders(a))
        case "create_reminder": return await calendar.createReminder(a)
        case "complete_reminder": return await calendar.completeReminder(a)
        case "delete_reminder": return await done(await calendar.prepareDeleteReminder(a))
        case "get_weather": return await weather(a)
        case "web_search":
            let found = await WebActions.search(a)
            trust(linksIn: found)
            return Security.external("ricerca web", found)
        case "read_webpage":
            guard let url = checked(a.string("url")) else { return Self.unknownAddress }
            return Security.external("pagina web", await WebActions.readPage(["url": url.absoluteString]))
        case "news": return await news(a)
        case "news_detail":
            guard let item = NewsFeed.givenItem(matching: a.string("about") ?? "") else { return "Tra le notizie date oggi non ce n'è una che corrisponda. Use web_search." }
            return Security.external("notizia", "[\(item.source)] \(item.title)\n\(item.summary)\n\(await WebActions.readPage(["url": item.link]).prefix(4000))")
        case "set_timer":
            guard let seconds = a.number("seconds"), seconds > 0 else { return "Durata non valida" }
            return await setTimer(seconds: seconds, label: a.string("label") ?? "timer")
        case "list_timers":
            guard !timers.isEmpty else { return "Nessun timer attivo." }
            return timers.values.sorted { $0.fire < $1.fire }
                .map { "\($0.label): mancano \(InstantCommand.spoken(seconds: max(1, Int($0.fire.timeIntervalSinceNow)), italian: true))" }.joined(separator: "; ") + "."
        case "cancel_timer":
            let wanted = a.string("label")?.lowercased()
            let chosen = timers.filter { wanted == nil || wanted == "" || $0.value.label.lowercased().contains(wanted!) }
            chosen.keys.forEach(cancelTimer)
            return chosen.isEmpty ? "Nessun timer da annullare." : chosen.count == 1 ? "Timer annullato." : "Annullati \(chosen.count) timer."
        case "set_alarm":
            guard let date = DateArg.parse(a["time"]), date > Date() else { return "Orario non valido: deve essere nel futuro." }
            return await setAlarm(date, label: a.string("label") ?? "Sveglia")
        case "cancel_alarms": return cancelAlarms()
        case "start_activity":
            let category = ActivityTracker.Category(rawValue: a.string("category") ?? "") ?? .other
            return activity.start(a.string("name") ?? "attività", category: category, at: a.number("started_minutes_ago").map { Date().addingTimeInterval(-$0 * 60) })
        case "stop_activity":
            endBreak()
            return activity.stop()
        case "pause_activity":
            let result = activity.pause()
            let minutes = max(1, min(120, Int(a.number("minutes") ?? 10)))
            if activity.current?.isPaused == true {
                endBreak()
                breakTimer = await startTimer(seconds: Double(minutes * 60), label: "pausa")
            }
            return result
        case "resume_activity":
            endBreak()
            return activity.resume()
        case "log_activity":
            let day = ActivityTracker.dayFrom(a.string("day"))
            var end = ActivityTracker.clockTime(a.string("end_time"), on: day)
            if end == nil, !Calendar.current.isDateInToday(day) { end = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: day) }
            return activity.log(a.string("name") ?? "attività", category: ActivityTracker.Category(rawValue: a.string("category") ?? "") ?? .study,
                                minutes: Int(a.number("minutes") ?? 0), end: end)
        case "delete_activity":
            let wasOpen = activity.current != nil
            let result = activity.delete(name: a.string("name"))
            if wasOpen, activity.current == nil { endBreak() }
            return result
        case "save_session_report": return activity.saveReport(a.string("text") ?? "", name: a.string("name"))
        case "activity_report": return activity.report(period: a.string("period") ?? "today", category: a.string("category"))
        case "set_study_plan":
            let exam = a.string("exam_date").flatMap { DateArg.parse($0) }
            if let said = a.string("exam_date"), !said.isEmpty, exam == nil { return "Data d'esame non valida: serve AAAA-MM-GG." }
            return studyPlan.set(a.string("subject") ?? "", exam: exam, weeklyHours: a.number("weekly_hours"))
        case "remove_study_subject": return studyPlan.remove(a.string("subject") ?? "")
        case "study_plan": return studyPlan.status()
        case "save_flashcards": return flashcards.add(topic: a.string("topic") ?? "", json: a.string("cards") ?? "")
        case "review_flashcards": return flashcards.due(topic: a.string("topic"), limit: Int(a.number("limit") ?? 10))
        case "grade_flashcard":
            guard let id = a.number("id"), let correct = a.bool("correct") else { return "Servono numero della scheda ed esito." }
            return flashcards.grade(id: Int(id), correct: correct)
        case "flashcards_summary": return flashcards.summary()
        case "remember": return memory.remember(a.string("fact") ?? "")
        case "forget":
            guard let query = a.string("query"), !query.isEmpty else { return "Cosa devo dimenticare?" }
            return memory.forget(query)
        case "list_memories": return memory.list()
        case "university": return await university(a)
        case "music": return await music(a)
        case "open_app": return await openApp(a.string("name") ?? "") ?? "Non riesco ad aprire \(a.string("name") ?? "questa app") da qui."
        case "open_url":
            guard let url = checked(a.string("url")) else { return Self.unknownAddress }
            return await UIApplication.shared.open(url) ? "Aperto \(url.host ?? "il sito")." : "Non riesco ad aprirlo."
        case "directions":
            var parts = URLComponents(string: "https://maps.apple.com/")!
            parts.queryItems = [URLQueryItem(name: "daddr", value: a.string("destination") ?? ""),
                                URLQueryItem(name: "dirflg", value: ["walk": "w", "transit": "r"][a.string("mode") ?? ""] ?? "d")]
            return await UIApplication.shared.open(parts.url!) ? "Aperte le indicazioni in Mappe." : "Non riesco ad aprire Mappe."
        case "compose_message": return await compose(a)
        case "call":
            switch await PhoneContacts.number(for: a.string("to") ?? "") {
            case .failure(let problem): return problem.text
            case .success(let found):
                guard let url = URL(string: "tel:\(found.value)") else { return "Numero non valido." }
                return await UIApplication.shared.open(url) ? "Chiamo \(found.name)." : "Da questo dispositivo non posso telefonare."
            }
        case "run_shortcut": return await shortcut(a)
        case "flashlight": return torch(a.bool("on") ?? true)
        case "battery": return Self.battery()
        case "daily_briefing": return await briefing()
        case "ask_mac":
            // Always his own sentence, never one written by the model: a web page cannot give orders to the Mac.
            guard let askMac, askMac(currentCommand) else { return "Il Mac non è collegato: per questo serve AL-76 acceso sul Mac." }
            return Self.handedToMac
        default: return "Strumento sconosciuto: \(name)"
        }
    }

    /// The Mac answers by itself: the phone's brain stops here.
    nonisolated static let handedToMac = "PASSATO AL MAC"
    private static let unknownAddress = "Indirizzo non aperto: non viene da una ricerca né dalle parole dell'utente. Cercalo prima con web_search."

    /// On the phone, as on the Mac, only purchases, passwords and sending mail ask first, and the phone does none of them.
    private func done(_ outcome: ToolOutcome) async -> String {
        switch outcome {
        case .result(let text), .image(_, let text): return text
        case .needsConfirmation(let action): return await action.run()
        }
    }

    // MARK: Web

    private func trust(linksIn text: String) {
        guard let regex = try? NSRegularExpression(pattern: #"https?://[^\]\s)]+"#) else { return }
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            if let range = Range(match.range, in: text) { trust(String(text[range])) }
        }
    }

    private func trust(_ link: String) {
        guard let host = URL(string: link)?.host?.lowercased() else { return }
        trustedHosts.insert(host.hasPrefix("www.") ? String(host.dropFirst(4)) : host)
    }

    private func checked(_ raw: String?) -> URL? {
        if case .allowed(let url) = Security.checkURL(raw ?? "", command: currentCommand, trustedHosts: trustedHosts) { return url }
        return nil
    }

    private func news(_ a: [String: Any]) async -> String {
        if a.bool("recap") == true {
            let given = NewsFeed.alreadyGiven()
            guard !given.isEmpty else { return "Oggi non ho ancora dato notizie." }
            return Security.external("notizie già date oggi", await NewsFeed.spoken(given, topic: nil))
        }
        let items = await NewsFeed.latest(topic: a.string("topic"), more: a.bool("more") ?? false)
        items.forEach { trust($0.link) }
        return Security.external("notizie", await NewsFeed.spoken(items, topic: a.string("topic")))
    }

    private func weather(_ a: [String: Any]) async -> String {
        if let named = a.string("location"), !named.isEmpty, currentCommand.lowercased().contains(named.lowercased()) {
            return await WebActions.weather(["location": named])
        }
        // On the mobile network the address says little about where one is: the phone's own position, rounded to about 10 km.
        guard let here = await place.rounded() else { return await WebActions.weather([:]) }
        return await WebActions.weather(["location": here])
    }

    // MARK: Timers and alarms

    private func setTimer(seconds: Double, label: String) async -> String {
        _ = await startTimer(seconds: seconds, label: label)
        return "Timer \(label == "timer" ? "" : "\"\(label)\" ")avviato: \(InstantCommand.spoken(seconds: Int(seconds), italian: true))."
    }

    /// It rings with a notification even with the app closed; with the app open AL-76 says it.
    private func startTimer(seconds: Double, label: String) async -> UUID {
        let id = UUID(), fire = Date().addingTimeInterval(seconds)
        let center = UNUserNotificationCenter.current()
        if (try? await center.requestAuthorization(options: [.alert, .sound])) == true {
            let content = UNMutableNotificationContent()
            content.title = "AL-76"
            content.body = label == "pausa" ? "La pausa è finita." : label == "timer" ? "Tempo scaduto." : "Tempo scaduto: \(label)."
            content.sound = .default
            content.interruptionLevel = .timeSensitive
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, fire.timeIntervalSinceNow), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: id.uuidString, content: content, trigger: trigger))
        }
        let task = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, fire.timeIntervalSinceNow)))
            guard !Task.isCancelled, let self else { return }
            self.timers[id] = nil
            if self.breakTimer == id { self.breakTimer = nil }
            // Asleep in the background in the meantime: the notification has already rung.
            if Date().timeIntervalSince(fire) < 3 { self.onTimer?(label) }
        }
        timers[id] = PhoneTimer(label: label, fire: fire, task: task)
        return id
    }

    private func cancelTimer(_ id: UUID) {
        timers[id]?.task.cancel()
        timers[id] = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id.uuidString])
    }

    private func endBreak() {
        breakTimer.map(cancelTimer)
        breakTimer = nil
    }

    private static var alarms: [String] {
        get { UserDefaults.standard.stringArray(forKey: "alarms") ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "alarms") }
    }

    private func setAlarm(_ date: Date, label: String) async -> String {
        guard #available(iOS 26.0, *) else {
            let made = await calendar.createReminder(["title": label, "due": Self.iso(date)])
            return made.contains("creato") ? "Su questa versione di iOS non posso puntare la sveglia: ho messo un promemoria, \(DirectCommand.spokenAlarm(date))." : made
        }
        do {
            guard try await AlarmManager.shared.requestAuthorization() == .authorized else {
                return "Non ho il permesso per le sveglie: si attiva in Impostazioni › App › AL-76."
            }
            let alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: label),
                                                stopButton: AlarmButton(text: "Ferma", textColor: .white, systemImageName: "stop.circle"))
            let attributes = AlarmAttributes<NoAlarmData>(presentation: AlarmPresentation(alert: alert), tintColor: HUD.cyan)
            let id = UUID()
            _ = try await AlarmManager.shared.schedule(id: id, configuration: .alarm(schedule: .fixed(date), attributes: attributes))
            Self.alarms.append(id.uuidString)
            return "Sveglia puntata: \(DirectCommand.spokenAlarm(date))."
        } catch {
            return "Non riesco a puntare la sveglia: \(error.localizedDescription)"
        }
    }

    private func cancelAlarms() -> String {
        guard #available(iOS 26.0, *) else { return "Non ho sveglie da togliere." }
        let active = Set(((try? AlarmManager.shared.alarms) ?? []).map(\.id))
        let mine = Self.alarms.compactMap(UUID.init).filter(active.contains)
        let failed = mine.filter { (try? AlarmManager.shared.cancel(id: $0)) == nil }
        Self.alarms = failed.map(\.uuidString)
        guard !mine.isEmpty else { return "Non ho sveglie attive: quelle dell'app Orologio si tolgono da lì." }
        return failed.isEmpty ? (mine.count == 1 ? "Sveglia tolta." : "Tolte \(mine.count) sveglie.") : "Non sono riuscito a togliere \(failed.count) sveglie."
    }

    static func iso(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return f.string(from: date)
    }

    // MARK: Briefing and university

    func briefing() async -> String {
        async let sky = weather([:])
        async let events = calendar.listEvents([:])
        async let reminders = calendar.listReminders([:])
        async let items = NewsFeed.latest(limit: 5)
        let study = activity.report(period: "yesterday", category: "study")
        return Security.external("briefing", """
        METEO: \(await sky)
        APPUNTAMENTI DI OGGI: \(await events)
        PROMEMORIA APERTI: \(await reminders)
        STUDIO IERI: \(study)
        PIANO DI STUDIO: \(studyPlan.briefingLine())
        NOTIZIE (dinne tre, una frase l'una, con la fonte): \(await NewsFeed.spoken(await items, topic: nil))
        """)
    }

    private func university(_ a: [String: Any]) async -> String {
        guard !UniversityClient.server.isEmpty else { return "L'università non è configurata: si fa nelle impostazioni dell'app." }
        let paths = ["presenze": "lezioni/rilevazione/list", "esiti_da_accettare": "esami/verbali/listFirmabili", "messaggi": "messages/list", "profilo": "user/me"]
        let action = a.string("action") ?? "agenda"
        do {
            if action == "agenda" {
                let from = DateArg.parse(a["from"]) ?? Date()
                let days = max(1, min(60, Int(a.number("days") ?? 1)))
                let lessons = try await UniversityClient.shared.lessons(from: from, days: days)
                let after = Calendar.current.date(byAdding: .day, value: days, to: from) ?? from
                let next = lessons.isEmpty ? (try? await UniversityClient.shared.lessons(from: after, days: 21))?.first : nil
                return UniversityClient.spoken(lessons, from: from, days: days, next: next)
            }
            let json: Any
            if action == "lezioni_iscritte" {
                json = try await UniversityClient.shared.get("lezioni/iscrizione/list", ["matricola": try await UniversityClient.shared.activeMatricola()])
            } else if let path = paths[action] {
                json = try await UniversityClient.shared.get(path)
            } else {
                return "Azione sconosciuta: \(action)"
            }
            return Security.external("università, \(action)", UniversityClient.readable(json))
        } catch {
            return error.localizedDescription
        }
    }

    // MARK: Music

    private func music(_ a: [String: Any]) async -> String {
        #if targetEnvironment(simulator)
        return "Sul simulatore non c'è musica."
        #else
        guard await withCheckedContinuation({ done in MPMediaLibrary.requestAuthorization { done.resume(returning: $0 == .authorized) } }) else {
            return "Serve il permesso per la musica, in Impostazioni › App › AL-76."
        }
        let player = MPMusicPlayerController.systemMusicPlayer
        switch a.string("action") ?? "status" {
        case "pause": player.pause(); return "Musica in pausa."
        case "next": player.skipToNextItem(); return "Brano successivo."
        case "previous": player.skipToPreviousItem(); return "Brano precedente."
        case "status":
            guard let item = player.nowPlayingItem else { return "Non sta suonando niente in Musica." }
            return "È \(item.title ?? "un brano senza titolo")\(item.artist.map { " di \($0)" } ?? "")."
        default:
            guard let query = a.string("query"), !query.isEmpty else {
                player.play()
                return "Riprendo la musica."
            }
            for property in [MPMediaItemPropertyTitle, MPMediaItemPropertyArtist, MPMediaItemPropertyAlbumTitle] {
                let found = MPMediaQuery.songs()
                found.addFilterPredicate(MPMediaPropertyPredicate(value: query, forProperty: property, comparisonType: .contains))
                guard let items = found.items, let first = items.first else { continue }
                player.setQueue(with: MPMediaItemCollection(items: items))
                player.play()
                return "Metto \(first.title ?? query)\(first.artist.map { " di \($0)" } ?? "")."
            }
            var parts = URLComponents(string: "https://music.apple.com/search")!
            parts.queryItems = [URLQueryItem(name: "term", value: query)]
            return await UIApplication.shared.open(parts.url!) ? "Non è nella libreria: ho aperto la ricerca in Musica." : "Non trovo \(query)."
        }
        #endif
    }

    // MARK: Apps and contacts

    private static let apps: [(names: [String], link: String)] = [
        (["whatsapp"], "whatsapp://"), (["telegram"], "tg://"), (["instagram"], "instagram://"), (["facebook"], "fb://"),
        (["youtube"], "youtube://"), (["spotify"], "spotify://"), (["netflix"], "nflx://"), (["tiktok"], "snssdk1233://"),
        (["gmail"], "googlegmail://"), (["google maps"], "comgooglemaps://"), (["chrome"], "googlechrome://"), (["discord"], "discord://"),
        (["teams", "microsoft teams"], "msteams://"), (["zoom"], "zoomus://"), (["github"], "github://"), (["amazon"], "com.amazon.mobile.shopping://"),
        (["chatgpt"], "chatgpt://"), (["claude"], "claude://"),
        (["safari"], "https://www.google.com"), (["mail", "posta"], "message://"), (["messaggi"], "sms:"), (["telefono"], "mobilephone://"),
        (["calendario"], "calshow://"), (["promemoria"], "x-apple-reminderkit://"), (["note"], "mobilenotes://"), (["foto"], "photos-redirect://"),
        (["file", "files"], "shareddocuments://"), (["musica", "apple music"], "music://"), (["mappe"], "maps://"), (["meteo"], "weather://"),
        (["orologio", "sveglie"], "clock-alarm://"), (["comandi", "comandi rapidi"], "shortcuts://"), (["app store"], "itms-apps://apps.apple.com"),
        (["podcast"], "podcasts://"), (["libri"], "ibooks://"), (["facetime"], "facetime://"), (["wallet"], "shoebox://"), (["salute"], "x-apple-health://"),
        (["casa"], "com.apple.home://"), (["dov'è"], "findmy://"), (["fotocamera"], "camera://"),
    ]

    /// Nil when the app is not known here or not installed.
    func openApp(_ said: String) async -> String? {
        let name = said.lowercased().trimmingCharacters(in: .whitespaces)
        if ["impostazioni", "impostazioni di al-76"].contains(name), let url = URL(string: UIApplication.openSettingsURLString) {
            return await UIApplication.shared.open(url) ? "Aperte le impostazioni di AL-76." : nil
        }
        guard let app = Self.apps.first(where: { $0.names.contains(name) }), let url = URL(string: app.link),
              await UIApplication.shared.open(url) else { return nil }
        return "Apro \(said)."
    }

    private func compose(_ a: [String: Any]) async -> String {
        let kind = a.string("kind") ?? "sms", text = a.string("text") ?? ""
        var parts = URLComponents()
        let name: String
        if kind == "email" {
            switch await PhoneContacts.email(for: a.string("to") ?? "") {
            case .failure(let problem): return problem.text
            case .success(let found):
                name = found.name
                parts.scheme = "mailto"
                parts.path = found.value
                parts.queryItems = [URLQueryItem(name: "subject", value: a.string("subject") ?? ""), URLQueryItem(name: "body", value: text)]
            }
        } else {
            switch await PhoneContacts.number(for: a.string("to") ?? "") {
            case .failure(let problem): return problem.text
            case .success(let found):
                name = found.name
                if kind == "whatsapp" {
                    parts.scheme = "whatsapp"
                    parts.host = "send"
                    parts.queryItems = [URLQueryItem(name: "phone", value: found.value), URLQueryItem(name: "text", value: text)]
                } else {
                    parts.scheme = "sms"
                    parts.path = found.value
                    parts.queryItems = [URLQueryItem(name: "body", value: text)]
                }
            }
        }
        // A plus in the text would be read as a space.
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let url = parts.url, await UIApplication.shared.open(url) else { return "Non riesco ad aprire l'app per scrivere a \(name)." }
        return "Messaggio per \(name) pronto, non ancora inviato: deve premere invia."
    }

    private func shortcut(_ a: [String: Any]) async -> String {
        guard let name = a.string("name"), !name.isEmpty else { return "Quale comando rapido?" }
        // A Shortcut can do anything: only one he named himself.
        guard currentCommand.lowercased().contains(name.lowercased()) else { return "Eseguo solo i comandi rapidi che l'utente chiama per nome." }
        var parts = URLComponents(string: "shortcuts://run-shortcut")!
        parts.queryItems = [URLQueryItem(name: "name", value: name)]
        if let input = a.string("input"), !input.isEmpty { parts.queryItems! += [URLQueryItem(name: "input", value: "text"), URLQueryItem(name: "text", value: input)] }
        return await UIApplication.shared.open(parts.url!) ? "Avviato il comando rapido \(name)." : "Non riesco ad avviarlo."
    }

    // MARK: Device

    private func torch(_ on: Bool) -> String {
        guard let light = AVCaptureDevice.default(for: .video), light.hasTorch, (try? light.lockForConfiguration()) != nil else { return "Qui non c'è la torcia." }
        light.torchMode = on ? .on : .off
        light.unlockForConfiguration()
        return on ? "Torcia accesa." : "Torcia spenta."
    }

    static func battery() -> String {
        let device = UIDevice.current
        device.isBatteryMonitoringEnabled = true
        guard device.batteryLevel >= 0 else { return "Non riesco a leggere la batteria." }
        return "La batteria è al \(Int((device.batteryLevel * 100).rounded())) per cento\(device.batteryState == .charging ? ", in carica" : "")."
    }

    private func look(question: String?) async -> PhoneToolResult {
        guard let photo = await camera.take() else { return PhoneToolResult(text: "Nessuna foto scattata.") }
        let jpeg = photo.jpegData(compressionQuality: 0.7)
        return PhoneToolResult(text: "Foto allegata. Guardala e rispondi: \(question ?? "descrivi cosa vedi")", jpeg: jpeg)
    }
}

/// The alarms of AL-76 carry nothing besides their title.
@available(iOS 26.0, *)
nonisolated struct NoAlarmData: AlarmMetadata {}

/// Names said by voice → a number or an address from the contacts.
enum PhoneContacts {
    struct Found { let name: String; let value: String }
    struct Problem: Error { let text: String }

    static func number(for who: String) async -> Result<Found, Problem> {
        let digits = who.filter { $0.isNumber || $0 == "+" }
        if digits.count >= 3, !who.contains(where: \.isLetter) { return .success(Found(name: who, value: digits)) }
        return await find(who, key: CNContactPhoneNumbersKey, missing: "non ha un numero") { contact in
            (contact.phoneNumbers.first { $0.label == CNLabelPhoneNumberMobile || $0.label == CNLabelPhoneNumberiPhone } ?? contact.phoneNumbers.first)
                .map { $0.value.stringValue.filter { $0.isNumber || $0 == "+" } }
        }
    }

    static func email(for who: String) async -> Result<Found, Problem> {
        if who.contains("@") { return .success(Found(name: who, value: who)) }
        return await find(who, key: CNContactEmailAddressesKey, missing: "non ha un indirizzo email") { $0.emailAddresses.first.map { String($0.value) } }
    }

    private static func find(_ who: String, key: String, missing: String, value: @escaping (CNContact) -> String?) async -> Result<Found, Problem> {
        let store = CNContactStore()
        guard (try? await store.requestAccess(for: .contacts)) == true else {
            return .failure(Problem(text: "Serve il permesso per i contatti, in Impostazioni › App › AL-76."))
        }
        let keys = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey, key] as [CNKeyDescriptor]
        let matches = (try? store.unifiedContacts(matching: CNContact.predicateForContacts(matchingName: who), keysToFetch: keys)) ?? []
        func name(_ c: CNContact) -> String { [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " ") }
        guard !matches.isEmpty else { return .failure(Problem(text: "Non trovo \(who) nei contatti.")) }
        let usable = matches.compactMap { c in value(c).map { Found(name: name(c), value: $0) } }
        guard let first = usable.first else { return .failure(Problem(text: "\(name(matches[0])) \(missing).")) }
        // Never to the wrong person: with more than one it asks.
        guard usable.count == 1 else {
            return .failure(Problem(text: "Ci sono più contatti: \(usable.prefix(5).map(\.name).joined(separator: ", ")). Chiedi all'utente quale."))
        }
        return .success(first)
    }
}

/// Where the phone is, only for the weather and only roughly.
@MainActor
final class PhonePlace: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<CLLocation?, Never>?
    private var turn = 0

    func rounded() async -> String? {
        guard waiting == nil else { return nil }
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyReduced
        if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted { return nil }
        let location = await withCheckedContinuation { continuation in
            waiting = continuation
            if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() } else { manager.requestLocation() }
            turn += 1
            let mine = turn
            Task {
                try? await Task.sleep(for: .seconds(8))
                if mine == self.turn { self.finish(nil) }
            }
        }
        return location.map { String(format: "%.1f,%.1f", locale: Locale(identifier: "en_US_POSIX"), $0.coordinate.latitude, $0.coordinate.longitude) }
    }

    private func finish(_ location: CLLocation?) {
        waiting?.resume(returning: location)
        waiting = nil
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated {
            guard waiting != nil else { return }
            switch manager.authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
            case .denied, .restricted: finish(nil)
            default: break
            }
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated { finish(locations.last) }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated { finish(nil) }
    }
}

/// The system camera, over whatever is on screen.
@MainActor
final class PhoneCamera: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    private var waiting: CheckedContinuation<UIImage?, Never>?

    func take() async -> UIImage? {
        guard UIImagePickerController.isSourceTypeAvailable(.camera), waiting == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where: { $0.activationState == .foregroundActive }),
              var top = scene.keyWindow?.rootViewController else { return nil }
        while let next = top.presentedViewController { top = next }
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = self
        picker.modalPresentationStyle = .fullScreen
        let photo = await withCheckedContinuation { continuation in
            waiting = continuation
            top.present(picker, animated: true)
        }
        return photo.map(Self.smaller)
    }

    /// 1280 points on the long side are enough to read a label, and travel quickly.
    private static func smaller(_ image: UIImage) -> UIImage {
        let scale = min(1, 1280 / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true)
        waiting?.resume(returning: info[.originalImage] as? UIImage)
        waiting = nil
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
        waiting?.resume(returning: nil)
        waiting = nil
    }
}
