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
    /// Дополнительно: исходное предложение, устойчивое выражение.
    let note: String?

    var attributed: AttributedString {
        (try? AttributedString(markdown: text)) ?? AttributedString(text)
    }
    var plain: String { text.replacingOccurrences(of: "**", with: "") }
    /// Разбор одной строкой: форма · функция · пометка (пустые пропускаются).
    var analysis: String { [form, function, note ?? ""].filter { !$0.isEmpty }.joined(separator: " · ") }
}

/// Модуль учебника: свои слова, предложения и грамматика.
struct Module: Identifiable {
    let id: Int
    /// Тема грамматики: «Причастия», «Герундий».
    let grammar: String
    /// Что выделено в предложении, в родительном падеже: «причастия», «слова».
    let subject: String
    /// Название теста на форму: «Определи форму причастия».
    let formQuiz: String
    let forms: [String]
    let functions: [String]
    var words: [Word] = []
    var sentences: [Sentence] = []

    var title: String { "Модуль \(id). \(grammar)" }

    static let all = [
        Module(id: 2, grammar: "Причастия", subject: "причастия", formQuiz: "Определи форму причастия",
               forms: ["PI Indef. Active", "PI Indef. Passive", "PI Perfect Active", "PI Perfect Passive", "PII"],
               functions: ["определение", "обстоятельство", "часть сказуемого", "НПО"]),
        // В разборе герундия встречаются и причастия, и отглагольные существительные
        Module(id: 3, grammar: "Герундий", subject: "слова", formQuiz: "Определи форму герундия",
               forms: ["G Indef. Active", "G Indef. Passive", "G Perfect Active", "G Perfect Passive", "VN", "PI Indef. Active"],
               functions: ["подлежащее", "часть сказуемого", "прямое дополнение", "предложное дополнение", "определение", "обстоятельство"]),
    ]
}

@MainActor @Observable
final class Store {
    let modules: [Module]
    /// Номер выбранного модуля, запоминается между запусками.
    private(set) var moduleID: Int
    /// id → счёт подряд верных ответов; 3 и больше = выучено.
    private(set) var scores: [String: Int]

    private let key = "scores"

    init() {
        let modules = Module.all.map { m in
            var m = m
            m.words = Self.load("words\(m.id)")
            m.sentences = Self.load("sentences\(m.id)")
            return m
        }
        let saved = UserDefaults.standard.integer(forKey: "module")
        self.modules = modules
        moduleID = modules.contains { $0.id == saved } ? saved : modules[modules.count - 1].id
        scores = (UserDefaults.standard.dictionary(forKey: key) as? [String: Int]) ?? [:]
    }

    var module: Module { modules.first { $0.id == moduleID } ?? modules[0] }

    func select(module id: Int) {
        moduleID = id
        UserDefaults.standard.set(id, forKey: "module")
    }
    var words: [Word] { module.words }
    var sentences: [Sentence] { module.sentences }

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
