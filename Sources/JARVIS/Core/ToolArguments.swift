import Foundation

// Shared with the iPhone app: what a tool receives and what it gives back.

/// An action that must be confirmed by voice before it runs (e.g. sending an email).
struct PendingAction {
    let summary: String
    /// Only truly delicate actions (scripts, Shortcuts, memories): after the "yes"
    /// Touch ID is needed too. Everything else is done by voice: JARVIS exists so you do not touch the Mac.
    var secure = false
    /// User rule (8 November 2026): the "yes" only for purchases, passwords and sending email
    /// (plus robot moves the model judges dangerous). Without this the action runs at once.
    var alwaysAsk = false
    let run: () async -> String
    /// To do if the user answers no: for example closing a window left open.
    var onCancel: (() -> Void)?
    /// The result is data for the model (a page to read): after the "yes" it goes back to the model with the
    /// request it was for, it is not read aloud. 25 November: the raw English page was read for 2 minutes.
    var forModel = false
    /// The user's request the action was prepared for.
    var request: String?
}

enum ToolOutcome {
    case result(String)
    case needsConfirmation(PendingAction)
    /// An image (JPEG) to show the model, with a text note.
    case image(Data, String)
}

/// Parses the dates the model passes to tools (ISO format, local time).
enum DateArg {
    static func parse(_ value: Any?) -> Date? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        let formats = ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd"]
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        let trimmed = text.replacingOccurrences(of: #"(Z|[+-]\d\d:?\d\d)$"#, with: "", options: .regularExpression)
        for format in formats {
            formatter.dateFormat = format
            if let date = formatter.date(from: trimmed) { return date }
        }
        return nil
    }

    static func spoken(_ date: Date, allDay: Bool = false) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = allDay ? "EEEE d MMMM" : "EEEE d MMMM HH:mm"
        return formatter.string(from: date)
    }
}

extension Dictionary where Key == String, Value == Any {
    func string(_ key: String) -> String? {
        if let s = self[key] as? String { return s.trimmingCharacters(in: .whitespacesAndNewlines) }
        if let n = self[key] as? NSNumber { return n.stringValue }
        return nil
    }

    func number(_ key: String) -> Double? {
        if let n = self[key] as? NSNumber { return n.doubleValue }
        if let s = self[key] as? String { return Double(s.replacingOccurrences(of: ",", with: ".")) }
        return nil
    }

    func bool(_ key: String) -> Bool? {
        if let b = self[key] as? Bool { return b }
        if let s = self[key] as? String { return ["true", "yes", "1", "on"].contains(s.lowercased()) }
        return nil
    }
}
