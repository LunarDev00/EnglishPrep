import SwiftUI

// MARK: - Общее

struct EmptyHint: View {
    var body: some View {
        ContentUnavailableView("Нет материала", systemImage: "tray", description: Text("В этом разделе пока пусто."))
    }
}

struct SessionDone: View {
    let correct: Int
    let total: Int
    let restart: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: correct == total ? "star.fill" : "flag.checkered")
                .font(.system(size: 56)).foregroundStyle(correct == total ? .yellow : .accentColor)
            Text("Готово!").font(.largeTitle.bold())
            Text("Верно \(correct) из \(total)").font(.title3).foregroundStyle(.secondary)
            Button("Ещё раз", action: restart).buttonStyle(.borderedProminent).controlSize(.large)
        }
        .padding()
    }
}

struct CounterBar: View {
    let index: Int
    let total: Int

    var body: some View {
        ProgressView(value: Double(index), total: Double(max(total, 1)))
            .padding(.horizontal)
    }
}

enum AnswerState { case none, right, wrong }

struct OptionButton: View {
    let title: String
    let state: AnswerState
    let action: () -> Void

    private var color: Color {
        switch state {
        case .none: .secondary.opacity(0.15)
        case .right: .green.opacity(0.35)
        case .wrong: .red.opacity(0.35)
        }
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .frame(maxWidth: .infinity, minHeight: 52)
                .padding(.horizontal, 12)
                .multilineTextAlignment(.center)
                .background(color, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("option")
    }
}

// MARK: - Карточки слов

struct FlashcardsView: View {
    @Environment(Store.self) private var store
    let words: [Word]
    @State private var queue: [Word] = []
    @State private var index = 0
    @State private var flipped = false
    @State private var known = 0

    var body: some View {
        ZStack {
            if words.isEmpty { EmptyHint() }
            else if index >= queue.count && !queue.isEmpty {
                SessionDone(correct: known, total: queue.count, restart: start)
            } else if let w = queue[safe: index] {
                VStack(spacing: 24) {
                    CounterBar(index: index, total: queue.count)
                    Spacer()
                    VStack(spacing: 12) {
                        Text(flipped ? w.ru : w.en)
                            .font(.largeTitle.bold()).multilineTextAlignment(.center)
                        if !flipped { Text("нажми, чтобы перевернуть").font(.footnote).foregroundStyle(.secondary) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 260)
                    .padding()
                    .background(.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 24))
                    .padding(.horizontal)
                    .onTapGesture { withAnimation { flipped.toggle() } }
                    Button("Прослушать", systemImage: "speaker.wave.2") { Speaker.say(w.bare) }
                    Spacer()
                    HStack(spacing: 12) {
                        OptionButton(title: "Не знаю", state: .wrong) { next(w, false) }
                        OptionButton(title: "Знаю", state: .right) { next(w, true) }
                    }
                    .padding()
                }
            }
        }
        .navigationTitle("Карточки")
        .onAppear { if queue.isEmpty { start() } }
    }

    private func start() {
        queue = store.ordered(words); index = 0; known = 0; flipped = false
    }

    private func next(_ w: Word, _ ok: Bool) {
        store.answer(w.id, correct: ok)
        if ok { known += 1 } else { queue.append(w) } // невыученное — ещё раз в конце
        flipped = false
        index += 1
    }
}

// MARK: - Тест с вариантами

struct WordQuizView: View {
    @Environment(Store.self) private var store
    let words: [Word]
    let enToRu: Bool
    @State private var queue: [Word] = []
    @State private var options: [Word] = []
    @State private var index = 0
    @State private var picked: Word?
    @State private var correct = 0

    var body: some View {
        ZStack {
            if words.count < 2 { EmptyHint() }
            else if index >= queue.count && !queue.isEmpty {
                SessionDone(correct: correct, total: queue.count, restart: start)
            } else if let w = queue[safe: index] {
                VStack(spacing: 20) {
                    CounterBar(index: index, total: queue.count)
                    Spacer()
                    Text(enToRu ? w.en : w.ru)
                        .font(.title.bold()).multilineTextAlignment(.center).padding(.horizontal)
                    if enToRu {
                        Button("Прослушать", systemImage: "speaker.wave.2") { Speaker.say(w.bare) }
                    }
                    Spacer()
                    VStack(spacing: 10) {
                        ForEach(options) { o in
                            OptionButton(title: enToRu ? o.ru : o.en, state: state(o, w)) { pick(o, w) }
                                .disabled(picked != nil)
                        }
                    }
                    .padding(.horizontal)
                    Button("Дальше") { advance() }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                        .opacity(picked == nil ? 0 : 1)
                        .padding(.bottom)
                }
            }
        }
        .navigationTitle(enToRu ? "EN → RU" : "RU → EN")
        .onAppear { if queue.isEmpty { start() } }
    }

    private func state(_ o: Word, _ w: Word) -> AnswerState {
        guard let picked else { return .none }
        if o == w { return .right }
        return o == picked ? .wrong : .none
    }

    private func start() {
        queue = store.ordered(words); index = 0; correct = 0; picked = nil; makeOptions()
    }

    private func makeOptions() {
        guard let w = queue[safe: index] else { return }
        options = (Array(words.filter { $0 != w }.shuffled().prefix(3)) + [w]).shuffled()
    }

    private func pick(_ o: Word, _ w: Word) {
        picked = o
        let ok = o == w
        if ok { correct += 1 }
        store.answer(w.id, correct: ok)
    }

    private func advance() {
        picked = nil; index += 1; makeOptions()
    }
}

// MARK: - Написать слово

struct TypingView: View {
    @Environment(Store.self) private var store
    let words: [Word]
    @State private var queue: [Word] = []
    @State private var index = 0
    @State private var input = ""
    @State private var result: Bool?
    @State private var correct = 0
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            if words.isEmpty { EmptyHint() }
            else if index >= queue.count && !queue.isEmpty {
                SessionDone(correct: correct, total: queue.count, restart: start)
            } else if let w = queue[safe: index] {
                VStack(spacing: 20) {
                    CounterBar(index: index, total: queue.count)
                    Spacer()
                    Text(w.ru).font(.title.bold()).multilineTextAlignment(.center).padding(.horizontal)
                    TextField("Слово по-английски", text: $input)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.asciiCapable)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focused)
                        .onSubmit { result == nil ? check(w) : advance() }
                        .padding(.horizontal)
                    if let result {
                        Label(result ? "Верно" : "Правильно: \(w.bare)",
                              systemImage: result ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(result ? .green : .red)
                            .font(.headline)
                    }
                    Spacer()
                    Button(result == nil ? "Проверить" : "Дальше") { result == nil ? check(w) : advance() }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                        .padding(.bottom)
                }
                .onAppear { focused = true }
            }
        }
        .navigationTitle("Написать слово")
        .onAppear { if queue.isEmpty { start() } }
    }

    private func normalize(_ s: String) -> String {
        s.lowercased()
            .replacingOccurrences(of: #"[^a-z ]"#, with: "", options: .regularExpression)
            .split(separator: " ").joined(separator: " ")
    }

    private func check(_ w: Word) {
        let ok = w.accepted.map(normalize).contains(normalize(input))
        result = ok
        if ok { correct += 1 }
        store.answer(w.id, correct: ok)
        Speaker.say(w.bare)
    }

    private func advance() {
        input = ""; result = nil; index += 1; focused = true
    }

    private func start() {
        queue = store.ordered(words); index = 0; correct = 0; input = ""; result = nil
    }
}

// MARK: - Перевод предложений

struct SentenceCardsView: View {
    @Environment(Store.self) private var store
    let sentences: [Sentence]
    @State private var queue: [Sentence] = []
    @State private var index = 0
    @State private var shown = false
    @State private var known = 0

    var body: some View {
        ZStack {
            if sentences.isEmpty { EmptyHint() }
            else if index >= queue.count && !queue.isEmpty {
                SessionDone(correct: known, total: queue.count, restart: start)
            } else if let s = queue[safe: index] {
                VStack(spacing: 16) {
                    CounterBar(index: index, total: queue.count)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text(s.attributed).font(.title3)
                            Button("Прослушать", systemImage: "speaker.wave.2") { Speaker.say(s.plain) }
                            if shown {
                                Divider()
                                Text(s.translation).font(.title3)
                                Text(s.analysis).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                    }
                    if shown {
                        HStack(spacing: 12) {
                            OptionButton(title: "Не смог", state: .wrong) { next(s, false) }
                            OptionButton(title: "Перевёл", state: .right) { next(s, true) }
                        }
                        .padding()
                    } else {
                        Button("Показать перевод") { withAnimation { shown = true } }
                            .buttonStyle(.borderedProminent).controlSize(.large).padding()
                    }
                }
            }
        }
        .navigationTitle("Перевод")
        .onAppear { if queue.isEmpty { start() } }
    }

    private func start() { queue = store.ordered(sentences); index = 0; known = 0; shown = false }

    private func next(_ s: Sentence, _ ok: Bool) {
        store.answer(s.id, correct: ok)
        if ok { known += 1 }
        shown = false; index += 1
    }
}

// MARK: - Форма / функция герундия

struct GrammarQuizView: View {
    enum Kind { case form, function }

    @Environment(Store.self) private var store
    let sentences: [Sentence]
    let kind: Kind
    var prompt = "Какая форма у выделенного слова?"
    var navTitle = "Форма"
    @State private var queue: [Sentence] = []
    @State private var index = 0
    @State private var picked: String?
    @State private var correct = 0

    private var pool: [Sentence] { sentences.filter { key($0) != nil } }
    /// Варианты — все формы (или функции), которые встречаются в выбранном наборе.
    private var options: [String] { Array(Set(pool.compactMap(key))).sorted() }

    private func key(_ s: Sentence) -> String? { kind == .form ? s.formKey : s.functionKey }

    var body: some View {
        ZStack {
            if pool.isEmpty { EmptyHint() }
            else if index >= queue.count && !queue.isEmpty {
                SessionDone(correct: correct, total: queue.count, restart: start)
            } else if let s = queue[safe: index], let answer = key(s) {
                VStack(spacing: 16) {
                    CounterBar(index: index, total: queue.count)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(prompt)
                                .font(.subheadline).foregroundStyle(.secondary)
                            Text(s.attributed).font(.title3)
                            if picked != nil {
                                Divider()
                                Text(s.translation)
                                Text(kind == .form ? s.form : s.function).font(.subheadline).foregroundStyle(.secondary)
                            }
                            // Вариантов бывает много (времена Модуля 1) — скроллим вместе с разбором
                            VStack(spacing: 10) {
                                ForEach(options, id: \.self) { o in
                                    OptionButton(title: o, state: state(o, answer)) { pick(o, s, answer) }
                                        .disabled(picked != nil)
                                }
                            }
                            .padding(.top, 8)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                    }
                    Button("Дальше") { picked = nil; index += 1 }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                        .opacity(picked == nil ? 0 : 1)
                        .padding(.bottom)
                }
            }
        }
        .navigationTitle(navTitle)
        .onAppear { if queue.isEmpty { start() } }
    }

    // Счёт хранится отдельно для формы и функции: одно предложение — два навыка.
    private func progressID(_ s: Sentence) -> String { "\(s.id)#\(kind == .form ? "form" : "func")" }

    private func state(_ o: String, _ answer: String) -> AnswerState {
        guard let picked else { return .none }
        if o == answer { return .right }
        return o == picked ? .wrong : .none
    }

    private func pick(_ o: String, _ s: Sentence, _ answer: String) {
        picked = o
        let ok = o == answer
        if ok { correct += 1 }
        store.answer(progressID(s), correct: ok)
    }

    private func start() {
        queue = pool.shuffled().sorted { store.score(progressID($0)) < store.score(progressID($1)) }
        index = 0; correct = 0; picked = nil
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
