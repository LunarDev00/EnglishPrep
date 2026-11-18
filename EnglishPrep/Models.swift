import Foundation
import AVFoundation
import Observation

struct Word: Codable, Identifiable, Hashable {
    let id: String
    let module: Int
    let unit: String
    let en: String
    let ru: String
    /// Подсказка по употреблению (для «трудных выражений»).
    let note: String?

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
    let module: Int
    let text: String
    let translation: String
    let form: String
    let function: String
    let formKey: String?
    let functionKey: String?
    /// Дополнительно: исходное предложение, устойчивое выражение.
    let note: String?

    var attributed: AttributedString {
        markdown(text)
    }
    var plain: String { text.replacingOccurrences(of: "**", with: "") }
    /// Разбор одной строкой: форма · функция · пометка (пустые пропускаются).
    var analysis: String { [form, function, note ?? ""].filter { !$0.isEmpty }.joined(separator: " · ") }
}

enum Grammar {
    // В разборе герундия встречаются и причастия, и отглагольные существительные
    static let forms = ["G Indef. Active", "G Indef. Passive", "G Perfect Active", "G Perfect Passive", "VN", "PI Indef. Active"]
    static let functions = ["подлежащее", "часть сказуемого", "прямое дополнение", "предложное дополнение", "определение", "обстоятельство"]
}

/// Модули учебника: названия и тест «определи …» для грамматики.
enum Modules {
    struct Quiz {
        let label: String    // строка меню тренировок
        let title: String    // заголовок экрана
        let prompt: String   // вопрос над предложением
    }

    static let names = [
        1: "Энергетика", 2: "Электротехника", 3: "Теплоэнергетика",
        4: "Возобновляемые источники", 5: "Радиотехника", 6: "Электроника",
        7: "Цифровые технологии", 8: "Выдающиеся учёные",
    ]

    static let quizzes = [
        1: Quiz(label: "Определи время и залог", title: "Время и залог", prompt: "Какие время и залог у сказуемого?"),
        2: Quiz(label: "Определи форму причастия", title: "Причастие", prompt: "Какая форма у выделенного слова?"),
        3: Quiz(label: "Определи форму герундия", title: "Форма", prompt: "Какая форма у выделенного слова?"),
        4: Quiz(label: "Определи конструкцию", title: "Конструкция", prompt: "Какая конструкция в предложении?"),
        5: Quiz(label: "Определи функцию инфинитива", title: "Функция инфинитива", prompt: "Какая функция у инфинитива?"),
        6: Quiz(label: "Определи способ выражения определения", title: "Определение", prompt: "Чем выражено определение?"),
        7: Quiz(label: "Определи тип условия", title: "Тип условия", prompt: "Какой это тип условного предложения?"),
        8: Quiz(label: "Определи тип придаточного", title: "Тип придаточного", prompt: "Какой это тип придаточного?"),
    ]
}

/// Глава теории из документа: абзацы, пункты списка и таблицы.
struct TheoryChapter: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let module: Int
    let blocks: [TheoryBlock]
}

struct TheoryBlock: Codable, Hashable {
    enum Kind: String, Codable { case text, bullet, table }

    let kind: Kind
    let text: String?
    let header: [String]?
    let rows: [[String]]?
}

/// Текст с **жирным** выделением из документа.
func markdown(_ s: String) -> AttributedString {
    (try? AttributedString(markdown: s)) ?? AttributedString(s)
}

@MainActor @Observable
final class Store {
    let words: [Word]
    let sentences: [Sentence]
    let theory: [TheoryChapter]
    /// id → счёт подряд верных ответов; 3 и больше = выучено.
    private(set) var scores: [String: Int]

    private let key = "scores"

    init() {
        words = Self.load("words", "words_m1", "words_all")
        sentences = Self.load("sentences", "sentences_m1", "sentences_all")
        theory = Self.load("theory", "theory_m1", "theory_all")
        scores = (UserDefaults.standard.dictionary(forKey: key) as? [String: Int]) ?? [:]
    }

    private static func load<T: Decodable>(_ names: String...) -> [T] {
        names.flatMap { name -> [T] in
            guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
                  let data = try? Data(contentsOf: url) else { return [] }
            return (try? JSONDecoder().decode([T].self, from: data)) ?? []
        }
    }

    var units: [String] { unique(words.map(\.unit)) }
    var topics: [String] { unique(sentences.map(\.topic)) }
    /// 1 и 3: модули, по которым есть материал.
    var modules: [Int] {
        var seen = Set<Int>()
        return (words.map(\.module) + sentences.map(\.module) + theory.map(\.module)).sorted().filter { seen.insert($0).inserted }
    }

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

extension Store {
    func uniqueUnits(_ w: [Word]) -> [String] {
        var seen = Set<String>()
        return w.map(\.unit).filter { seen.insert($0).inserted }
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
