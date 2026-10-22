import SwiftUI

struct HomeView: View {
    @Environment(Store.self) private var store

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
            Tab(store.module.grammar, systemImage: "text.word.spacing") { SentencesHome() }
            Tab("Теория", systemImage: "lightbulb") { TheoryView() }
        }
    }
}

/// Выбор модуля учебника: слова, предложения и теория переключаются вместе.
struct ModulePicker: View {
    @Environment(Store.self) private var store

    var body: some View {
        Picker("Модуль", selection: Binding(get: { store.moduleID }, set: { store.select(module: $0) })) {
            ForEach(store.modules) { Text($0.title).tag($0.id) }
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
    @State private var unit: String?

    private var words: [Word] { store.words.filter { unit == nil || $0.unit == unit } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ModulePicker()
                    SectionPicker(all: store.units, selection: $unit)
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
            .onChange(of: store.moduleID) { unit = nil }
        }
    }
}

struct SentencesHome: View {
    @Environment(Store.self) private var store
    @State private var topic: String?

    private var sentences: [Sentence] { store.sentences.filter { topic == nil || $0.topic == topic } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ModulePicker()
                    SectionPicker(all: store.topics, selection: $topic)
                    ProgressRow(learned: sentences.filter { store.isLearned($0.id) }.count, total: sentences.count)
                }
                Section("Тренировка") {
                    NavigationLink { SentenceCardsView(sentences: sentences) } label: {
                        Label("Перевод предложений", systemImage: "text.bubble")
                    }
                    NavigationLink { GrammarQuizView(sentences: sentences, kind: .form) } label: {
                        Label(store.module.formQuiz, systemImage: "puzzlepiece")
                    }
                    NavigationLink { GrammarQuizView(sentences: sentences, kind: .function) } label: {
                        Label("Определи функцию", systemImage: "arrow.triangle.branch")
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
            .navigationTitle(store.module.grammar)
            .onChange(of: store.moduleID) { topic = nil }
        }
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
            if let note = sentence.note { Section("Пометка") { Text(note) } }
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
