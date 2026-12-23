import AVFoundation
import NaturalLanguage
import Speech

/// AL-76's voice on the phone: iOS's own, turned into the same clips the Mac sends, so the robottino's mouth
/// follows the real level and "stop" works in the same way.
@MainActor
final class PhoneVoice {
    private let synthesizer = AVSpeechSynthesizer()

    static var chosen: String {
        get { UserDefaults.standard.string(forKey: "voice") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "voice") }
    }

    /// The voices of a language on this device, the best first.
    static func voices(_ language: String) -> [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix(language) && !$0.voiceTraits.contains(.isNoveltyVoice) }
            .sorted { $0.quality.rawValue == $1.quality.rawValue ? $0.name < $1.name : $0.quality.rawValue > $1.quality.rawValue }
    }

    private static func voice(for text: String) -> AVSpeechSynthesisVoice? {
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = [.italian, .english]
        recognizer.processString(text)
        // Short sentences with an English name ("Apro Spotify.") stay Italian unless it is nearly certain.
        if (recognizer.languageHypotheses(withMaximum: 2)[.english] ?? 0) > 0.95, text.count > 25 {
            return voices("en-GB").first ?? AVSpeechSynthesisVoice(language: "en-GB")
        }
        return AVSpeechSynthesisVoice(identifier: chosen) ?? voices("it").first ?? AVSpeechSynthesisVoice(language: "it-IT")
    }

    /// One sentence at a time: the first is heard while the others are being made.
    static func sentences(_ text: String) -> [String] {
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        return tokenizer.tokens(for: text.startIndex..<text.endIndex).map { text[$0].trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    func clip(_ text: String, like whole: String) async -> PhoneClip? {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = Self.voice(for: whole)
        let collector = Collector()
        return await withCheckedContinuation { continuation in
            collector.done = { continuation.resume(returning: $0) }
            synthesizer.write(utterance) { buffer in
                guard let pcm = buffer as? AVAudioPCMBuffer else { return }
                if pcm.frameLength == 0 { collector.finish() } else { collector.add(pcm) }
            }
            // Never stuck on a voice that does not answer.
            DispatchQueue.global().asyncAfter(deadline: .now() + 15) { collector.finish() }
        }
    }

    private final class Collector: @unchecked Sendable {
        private let lock = NSLock()
        private var samples: [Float] = []
        private var rate: UInt32 = 22_050
        var done: ((PhoneClip?) -> Void)?

        func add(_ buffer: AVAudioPCMBuffer) {
            let count = Int(buffer.frameLength)
            var new: [Float] = []
            if let data = buffer.floatChannelData {
                new = Array(UnsafeBufferPointer(start: data[0], count: count))
            } else if let data = buffer.int16ChannelData {
                new = (0..<count).map { Float(data[0][$0]) / 32_768 }
            } else if let data = buffer.int32ChannelData {
                new = (0..<count).map { Float(data[0][$0]) / 2_147_483_648 }
            }
            lock.withLock {
                samples += new
                rate = UInt32(buffer.format.sampleRate)
            }
        }

        func finish() {
            let (call, clip) = lock.withLock { () -> (((PhoneClip?) -> Void)?, PhoneClip?) in
                defer { done = nil }
                return (done, samples.isEmpty ? nil : PhoneClip(id: 0, sampleRate: rate, samples: samples))
            }
            call?(clip)
        }
    }
}

/// From the recorded phrase to text, on the phone: the voice does not leave it.
enum PhoneTranscriber {
    enum Failure: Error { case notAllowed, unavailable, nothing }

    static func text(of samples: [Float], hints: [String]) async throws -> String {
        guard await PhoneEar.askPermission() else { throw Failure.notAllowed }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "it-IT")), recognizer.isAvailable,
              let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false),
              // A moment of silence at the end: without it the last word is sometimes lost.
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count + 6_400)) else { throw Failure.unavailable }
        buffer.frameLength = buffer.frameCapacity
        let out = buffer.floatChannelData![0]
        out.update(repeating: 0, count: Int(buffer.frameCapacity))
        samples.withUnsafeBufferPointer { out.update(from: $0.baseAddress!, count: samples.count) }
        let request = SFSpeechAudioBufferRecognitionRequest()
        #if targetEnvironment(simulator)
        // The simulator has no model: only there, and only with test phrases, Apple's online one is used.
        request.requiresOnDeviceRecognition = false
        #else
        guard recognizer.supportsOnDeviceRecognition else { throw Failure.unavailable }
        request.requiresOnDeviceRecognition = true
        #endif
        request.shouldReportPartialResults = false
        request.addsPunctuation = true
        request.contextualStrings = ["AL-76", "Ehi Al"] + hints
        request.append(buffer)
        request.endAudio()
        return try await withCheckedThrowingContinuation { continuation in
            let once = Once(continuation)
            let task = recognizer.recognitionTask(with: request) { result, error in
                if let result, result.isFinal {
                    let text = result.bestTranscription.formattedString
                    once.finish(text.isEmpty ? .failure(Failure.nothing) : .success(text))
                } else if let error {
                    // 1110: no voice in what was recorded.
                    once.finish(.failure((error as NSError).code == 1110 ? Failure.nothing : Failure.unavailable))
                }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 20) {
                if once.finish(.failure(Failure.unavailable)) { task.cancel() }
            }
        }
    }

    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<String, Error>?
        init(_ continuation: CheckedContinuation<String, Error>) { self.continuation = continuation }

        @discardableResult
        func finish(_ result: Result<String, Error>) -> Bool {
            let waiting = lock.withLock { () -> CheckedContinuation<String, Error>? in
                defer { continuation = nil }
                return continuation
            }
            waiting?.resume(with: result)
            return waiting != nil
        }
    }
}
