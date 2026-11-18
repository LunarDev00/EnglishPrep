import SwiftUI

struct HomeView: View {
    var body: some View {
        #if DEBUG
        // Для проверки на симуляторе: simctl launch … -screen form|function|cards|quiz|typing|sentences
        if let screen = UserDefaults.standard.string(forKey: "screen") {
            NavigationStack { DebugScreen(name: screen) }
        } else { tabs }
        #else
        tabs
        #endif
    }

    private var tabs: some View {
        TabView {
            Tab("Слова", systemImage: "character.book.closed") { WordsHome() }
            Tab("Грамматика", systemImage: "text.word.spacing") { SentencesHome() }
            Tab("Теория", systemImage: "lightbulb") { TheoryView() }
        }
    }
}

/// Переключатель между модулями («Модуль 1 · Энергетика» и т. д.).
struct ModulePicker: View {
    let modules: [Int]
    @Binding var selection: Int

    var body: some View {
        if modules.count > 1 {
            Picker("Модуль", selection: $selection) {
                ForEach(modules, id: \.self) { m in
                    Text("Модуль \(m) · \(Modules.names[m] ?? "")").tag(m)
                }
            }
            .accessibilityIdentifier("modulePicker")
        }
    }
}

/// Выбор раздела: «Все» или конкретный юнит / тема.
struct SectionPicker: View {
    let all: [String]
    @Binding var selection: String?

    var body: some View {
        Picker("Раздел", selection: $selection) {
            Text("Все").tag(String?.none)
            ForEach(all, id: \.self) { Text($0).tag(String?.some($0)) }
        }
    }
}

struct ProgressRow: View {
    let learned: Int
    let total: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Выучено")
                Spacer()
                Text("\(learned) из \(total)").monospacedDigit().foregroundStyle(.secondary)
            }
            ProgressView(value: Double(learned), total: Double(max(total, 1)))
                .tint(.green)
        }
    }
}

struct WordsHome: View {
    @Environment(Store.self) private var store
    @AppStorage("module") private var module = 3
    @State private var unit: String?

    private var words: [Word] { store.words.filter { $0.module == module && (unit == nil || $0.unit == unit) } }
    private var units: [String] { store.uniqueUnits(store.words.filter { $0.module == module }) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ModulePicker(modules: store.modules, selection: $module)
                    SectionPicker(all: units, selection: $unit)
                    ProgressRow(learned: words.filter { store.isLearned($0.id) }.count, total: words.count)
                }
                Section("Тренировка") {
                    NavigationLink { FlashcardsView(words: words) } label: {
                        Label("Карточки", systemImage: "rectangle.on.rectangle.angled")
                    }
                    NavigationLink { WordQuizView(words: words, enToRu: true) } label: {
                        Label("Тест EN → RU", systemImage: "checklist")
                    }
                    NavigationLink { WordQuizView(words: words, enToRu: false) } label: {
                        Label("Тест RU → EN", systemImage: "checklist.checked")
                    }
                    NavigationLink { TypingView(words: words) } label: {
                        Label("Написать слово", systemImage: "keyboard")
                    }
                }
                Section("Список") {
                    ForEach(words) { w in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(w.en).font(.body.weight(.medium))
                                Text(w.ru).font(.subheadline).foregroundStyle(.secondary)
                                if let note = w.note, !note.isEmpty {
                                    Text(note).font(.caption2).foregroundStyle(.tertiary)
                                }
                            }
                            Spacer()
                            if store.isLearned(w.id) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { Speaker.say(w.bare) }
                    }
                }
            }
            .navigationTitle("Слова")
        }
    }
}

struct SentencesHome: View {
    @Environment(Store.self) private var store
    @AppStorage("module") private var module = 3
    @State private var topic: String?

    private var sentences: [Sentence] { store.sentences.filter { $0.module == module && (topic == nil || $0.topic == topic) } }
    private var hasFormKeys: Bool { sentences.contains { $0.formKey != nil } }
    private var hasFunctionKeys: Bool { sentences.contains { $0.functionKey != nil } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ModulePicker(modules: store.modules, selection: $module)
                    SectionPicker(all: topics, selection: $topic)
                    ProgressRow(learned: sentences.filter { store.isLearned($0.id) }.count, total: sentences.count)
                }
                Section("Тренировка") {
                    NavigationLink { SentenceCardsView(sentences: sentences) } label: {
                        Label("Перевод предложений", systemImage: "text.bubble")
                    }
                    if hasFormKeys, let quiz = Modules.quizzes[module] {
                        NavigationLink {
                            GrammarQuizView(sentences: sentences, kind: .form,
                                            prompt: quiz.prompt, navTitle: quiz.title)
                        } label: {
                            Label(quiz.label, systemImage: "puzzlepiece")
                        }
                    }
                    if hasFunctionKeys {
                        NavigationLink { GrammarQuizView(sentences: sentences, kind: .function) } label: {
                            Label("Определи функцию", systemImage: "arrow.triangle.branch")
                        }
                    }
                }
                Section("Все предложения") {
                    ForEach(sentences) { s in
                        NavigationLink { SentenceDetail(sentence: s) } label: {
                            Text(s.attributed).lineLimit(2)
                        }
                    }
                }
            }
            .navigationTitle("Грамматика")
            .onChange(of: module) { topic = nil }
        }
    }

    private var topics: [String] {
        var seen = Set<String>()
        return store.sentences.filter { $0.module == module }.map(\.topic).filter { seen.insert($0).inserted }
    }
}

struct SentenceDetail: View {
    let sentence: Sentence

    var body: some View {
        List {
            Section {
                Text(sentence.attributed).font(.title3)
                Button("Прослушать", systemImage: "speaker.wave.2") { Speaker.say(sentence.plain) }
            }
            Section("Перевод") { Text(sentence.translation) }
            if !sentence.form.isEmpty { Section("Форма") { Text(sentence.form) } }
            if !sentence.function.isEmpty { Section("Функция") { Text(sentence.function) } }
            if let note = sentence.note { Section("Разбор") { Text(note) } }
        }
        .navigationTitle(sentence.topic)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
private struct DebugScreen: View {
    @Environment(Store.self) private var store
    let name: String

    var body: some View {
        switch name {
        case "cards": FlashcardsView(words: store.words)
        case "quiz": WordQuizView(words: store.words, enToRu: true)
        case "typing": TypingView(words: store.words)
        case "sentences": SentenceCardsView(sentences: store.sentences)
        case "function": GrammarQuizView(sentences: store.sentences, kind: .function)
        default: GrammarQuizView(sentences: store.sentences, kind: .form)
        }
    }
}
#endif
