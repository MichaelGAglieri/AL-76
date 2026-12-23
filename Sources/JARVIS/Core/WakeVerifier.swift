import Foundation

/// Second wake word check on Whisper's text: accepts only if the phrase really holds the call "Ehi Al".
/// Until 16 November the wake word was "Jarvis"; then the project became AL-76 and the user chose "Ehi Al".
enum WakeVerifier {
    /// The call as the fixed sentences say it ("Per finire dica: Ehi Al, basta scrivere.").
    static let call = "Ehi Al"

    /// What Whisper is told it may hear. Without it "Ehi Al" came out as "Eyal", "E al" or "Ehi, altri",
    /// or not at all; with it about four times in five (16 November, five Italian voices of the Mac).
    static let hint = " Ehi Al."

    private static let callWords: Set<String> = ["ehi", "hey", "hei", "ei", "eh", "ey", "ehy", "ehii", "heii"]
    private static let nameWords: Set<String> = ["al", "all", "hal", "hall", "ahl", "aal"]
    /// "Ehi Al" written as one word by Whisper.
    private static let fused: Set<String> = ["eyal", "eial", "ehial", "heyal", "heial", "ehyal", "eyall", "ehiall", "heyall"]
    /// Words before the call that keep it a call: "ok, ehi Al", "senti ehi Al".
    private static let leadIns: Set<String> = ["ok", "okay", "allora", "senti", "dai", "basta", "ciao", "no", "si"]

    /// How many words the call takes at `i` (1 or 2), or nil. A call opens the phrase, follows a
    /// punctuation mark or a word like "ok". "E al" counts only at the very start, where Whisper writes it
    /// for "Ehi Al" (16 November); none of the 1,820 phrases heard in the room until then began that way.
    /// "Ehi, altri", another way Whisper writes it, also only at the start.
    static func callLength(_ words: [String], at i: Int) -> Int? {
        guard words.indices.contains(i) else { return nil }
        if i > 0 {
            let previous = words[i - 1]
            let ends = previous.last.map { ".,!?;:".contains($0) } ?? false
            guard ends || leadIns.contains(normalize(previous)) else { return nil }
        }
        let w = normalize(words[i])
        if fused.contains(w) { return 1 }
        // "Al." or "Al," opening the phrase: Whisper lost the "Ehi" (17 November, four calls in a row
        // written "Al.", "Al. Apri il pdf…"). Only with the punctuation: "Al secondo passo" is not a call.
        if i == 0, w == "al", let mark = words[i].last, ".,!?".contains(mark) { return 1 }
        guard i + 1 < words.count else { return nil }
        let next = normalize(words[i + 1])
        if callWords.contains(w), nameWords.contains(next) { return 2 }
        if i == 0, w == "e", nameWords.contains(next) { return 2 }
        if i == 0, callWords.contains(w), next == "altri" { return 2 }
        return nil
    }

    /// Looser, anywhere in the first words: only when the small Whisper already heard the call
    /// and the large one wrote it differently ("e alle", "Eyall").
    private static func looseCallLength(_ words: [String], at i: Int) -> Int? {
        let w = normalize(words[i])
        if (3...6).contains(w.count), distance(w, "ehial") <= 1 || distance(w, "eyal") <= 1 { return 1 }
        guard i + 1 < words.count else { return nil }
        let next = normalize(words[i + 1])
        return (callWords.contains(w) || w == "e") && (nameWords.contains(next) || next.hasPrefix("al")) ? 2 : nil
    }

    static func startsWithCall(_ text: String) -> Bool {
        callLength(text.split(whereSeparator: { $0 == " " }).map(String.init), at: 0) != nil
    }

    /// The text without the call at its start ("Ehi Al, apri Safari" → "apri Safari"). Not "e al": with
    /// no call, in a conversation, "e al mare che tempo fa?" is a real question.
    static func strippingCall(_ text: String) -> String {
        let pattern = #"^\s*(?:(?:ehi|hey|hei|ei|eh|ey|ehy)[\s,.!]+(?:al|all|allo|alle|hal|hall)(?:[\s-]?76)?|eyal|eial|ehial|heyal|al(?=[,.!?]))(?=[\s,.!?;:]|$)[\s,.!?;:]*"#
        guard let range = text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) else { return text }
        return String(text[range.upperBound...])
    }

    /// Returns the command without the call, or nil if "Ehi Al" is not there.
    /// `loose`: looser recognition, only when the small Whisper has
    /// already heard the call and the large one wrote it differently.
    /// "Ehi Al, accendi la tv, Ehi Al, accendi la tv": said twice because the first time seemed lost
    /// (15 November). Twice the same command is not a new request, and as one it is an instant
    /// command (0 s) instead of a question for Claude (12 s).
    static func withoutRepetition(_ text: String) -> String {
        let pieces = text.components(separatedBy: CharacterSet(charactersIn: ".,!?;"))
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        func key(_ s: String) -> String { s.split(separator: " ").map { normalize(String($0)) }.filter { !$0.isEmpty }.joined(separator: " ") }
        // Groups "Ehi Al" + following pieces into requests.
        var requests: [[String]] = []
        for piece in pieces {
            if requests.isEmpty || startsWithCall(piece) { requests.append([piece]) } else { requests[requests.count - 1].append(piece) }
        }
        let keys = requests.map { key($0.joined(separator: " ")) }
        if requests.count >= 2, Set(keys).count == 1, !keys[0].isEmpty { return requests[0].joined(separator: ", ") }
        // "Ehi Al, che ore sono? Che ore sono?", "Accendi la tv. Accendi la tv.": the name only once or not at all.
        let named = pieces.first.map(startsWithCall) ?? false
        let content = named ? Array(pieces.dropFirst()) : pieces
        let keysContent = content.map(key)
        if content.count >= 2, content.count % 2 == 0, !keysContent.contains("") {
            let half = content.count / 2
            if Array(keysContent[..<half]) == Array(keysContent[half...]) {
                return (named ? pieces[0] + ", " : "") + content[..<half].joined(separator: ", ")
            }
        }
        return text
    }

    static func command(from text: String, loose: Bool = false) -> String? {
        let words = text.split(whereSeparator: { $0 == " " }).map(String.init)
        for i in words.indices.prefix(loose ? 3 : words.count) {
            guard let length = callLength(words, at: i) ?? (loose ? looseCallLength(words, at: i) : nil) else { continue }
            let after = words[(i + length)...].joined(separator: " ")
            let before = words[..<i].joined(separator: " ")
            let rest = after.isEmpty ? before : after
            return rest.trimmingCharacters(in: CharacterSet(charactersIn: " ,.;:!?-"))
        }
        return nil
    }

    /// "Mi sa che, ehi Al, ti ha dato ragione": at least two words before the call and some after.
    /// It may be a request or a remark to someone else.
    static func isNamedMidPhrase(_ text: String) -> Bool {
        let words = text.split(whereSeparator: { $0 == " " }).map(String.init)
        guard let i = words.indices.first(where: { callLength(words, at: $0) != nil }),
              let length = callLength(words, at: i) else { return false }
        return i >= 2 && i + length < words.count
    }

    /// Phrases Whisper writes instead of a hurried "Ehi Al" that the rules above miss: alone they are not
    /// enough to wake it, the voice must also be the user's. "Eion" for "Hey Al" (16 November); the list
    /// held the Italian-word versions of "Jarvis" ("già visto") before, and grows from diagnostica.log.
    static func isSoundalike(_ text: String) -> Bool {
        soundalikeHeads.contains(normalize(text))
    }

    /// "Eion, che ore sono": a misheard call, then the command. Only at the start;
    /// the caller accepts it only when the rest is a known command and the voice is the user's.
    static func soundalikeCommand(from text: String) -> String? {
        let words = text.split(whereSeparator: { $0 == " " }).map(String.init)
        guard words.count >= 2 else { return nil }
        for n in 1...min(3, words.count - 1) {
            let head = normalize(words[..<n].joined())
            guard soundalikeHeads.contains(head) else { continue }
            return words[n...].joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,.;:!?-"))
        }
        return nil
    }

    private static let soundalikeHeads: Set<String> = ["eion"]

    private static func normalize(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .filter(\.isLetter)
    }

    private static func distance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        var prev = Array(0...b.count)
        for i in 1...max(a.count, 1) where !a.isEmpty {
            var row = [i] + [Int](repeating: 0, count: b.count)
            for j in 1...max(b.count, 1) where !b.isEmpty {
                row[j] = min(prev[j] + 1, row[j - 1] + 1, prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            prev = row
        }
        return prev[b.count]
    }
}
