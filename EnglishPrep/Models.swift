import Foundation
import AVFoundation
import Observation

struct Word: Codable, Identifiable, Hashable {
    let id: String
    let unit: String
    let en: String
    let ru: String

    /// Слово без пометки части речи: «relate (v.)» → «relate», «refer (to) (v.)» → «refer (to)».
    var bare: String {
        en.replacingOccurrences(of: #"\s*\((v|n|adj|adv|prep)\.[^)]*\)"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    /// Допустимые ответы при вводе: со скобками и без них («refer to» и «refer»).
    var accepted: [String] {
        [bare.replacingOccurrences(of: #"[()]"#, with: "", options: .regularExpression),
         bare.replacingOccurrences(of: #"\s*\([^)]*\)"#, with: "", options: .regularExpression)]
    }
}

struct Sentence: Codable, Identifiable, Hashable {
    let id: String
    let topic: String
    let text: String
    let translation: String
    let form: String
    let function: String
    let formKey: String?
    let functionKey: String?

    var attributed: AttributedString {
        (try? AttributedString(markdown: text)) ?? AttributedString(text)
    }
    var plain: String { text.replacingOccurrences(of: "**", with: "") }
}

enum Grammar {
    static let forms = ["PI Indef. Active", "PI Indef. Passive", "PI Perfect Active", "PI Perfect Passive", "PII"]
    static let functions = ["определение", "обстоятельство", "часть сказуемого", "НПО"]
}

@MainActor @Observable
final class Store {
    let words: [Word]
    let sentences: [Sentence]
    /// id → счёт подряд верных ответов; 3 и больше = выучено.
    private(set) var scores: [String: Int]

    private let key = "scores"

    init() {
        words = Self.load("words")
        sentences = Self.load("sentences")
        scores = (UserDefaults.standard.dictionary(forKey: key) as? [String: Int]) ?? [:]
    }

    private static func load<T: Decodable>(_ name: String) -> [T] {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([T].self, from: data)) ?? []
    }

    var units: [String] { unique(words.map(\.unit)) }
    var topics: [String] { unique(sentences.map(\.topic)) }

    func score(_ id: String) -> Int { scores[id] ?? 0 }
    func isLearned(_ id: String) -> Bool { score(id) >= 3 }

    func answer(_ id: String, correct: Bool) {
        scores[id] = correct ? score(id) + 1 : 0
        UserDefaults.standard.set(scores, forKey: key)
    }

    func reset() {
        scores = [:]
        UserDefaults.standard.removeObject(forKey: key)
    }

    /// Сначала слабые, внутри уровня — случайно.
    func ordered<T: Identifiable>(_ items: [T]) -> [T] where T.ID == String {
        items.shuffled().sorted { score($0.id) < score($1.id) }
    }

    private func unique(_ a: [String]) -> [String] {
        var seen = Set<String>()
        return a.filter { seen.insert($0).inserted }
    }
}

@MainActor
enum Speaker {
    private static let synth = AVSpeechSynthesizer()

    static func say(_ text: String) {
        // Без .playback синтез молчит при включённом беззвучном режиме
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "en-US")
        u.rate = 0.45
        synth.stopSpeaking(at: .immediate)
        synth.speak(u)
    }
}
