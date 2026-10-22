import SwiftUI

/// Теория к модулю: формы, функции и короткие правила.
private struct Theory {
    let formsTitle: String
    /// Обозначение, название, пример, что выражает.
    let forms: [(String, String, String, String)]
    /// Название, объяснение.
    let functions: [(String, String)]
    /// Дополнительные разделы: заголовок → пункты.
    var extra: [(String, [(String, String)])] = []

    static func of(_ module: Int) -> Theory { module == 3 ? gerund : participles }

    static let participles = Theory(
        formsTitle: "Формы причастия",
        forms: [
            ("PI Indef. Active", "Participle I, действительный залог", "writing", "одновременность"),
            ("PI Indef. Passive", "Participle I, страдательный залог", "being written", "одновременность"),
            ("PI Perfect Active", "Perfect Participle, действительный", "having written", "предшествование"),
            ("PI Perfect Passive", "Perfect Participle, страдательный", "having been written", "предшествование"),
            ("PII", "Participle II (только страдательный)", "written", "действие над предметом"),
        ],
        functions: [
            ("Определение", "Стоит перед существительным или после него, отвечает на вопрос «какой?». Переводится причастием (-ущ-/-ющ-, -ащ-/-ящ-, -нн-, -м-) или придаточным «который…»."),
            ("Обстоятельство", "Времени, причины, условия, образа действия, уступки. Переводится деепричастием (-я, -в), придаточным предложением или оборотом «при…»."),
            ("НПО", "Независимый причастный оборот: у причастия свой «подлежащий». В начале предложения — «когда, так как, после того как, если». В конце — «и, а, но, причём, при этом»."),
            ("Часть сказуемого", "Причастие входит в форму глагола: Continuous (is writing), Perfect (has written), Passive (is written)."),
        ]
    )

    static let gerund = Theory(
        formsTitle: "Формы герундия",
        forms: [
            ("G Indef. Active", "герундий, действительный залог", "heating", "одновременность"),
            ("G Indef. Passive", "герундий, страдательный залог", "being heated", "одновременность"),
            ("G Perfect Active", "Perfect, действительный залог", "having heated", "предшествование"),
            ("G Perfect Passive", "Perfect, страдательный залог", "having been heated", "предшествование"),
            ("VN", "отглагольное существительное", "the heating of water", "не имеет времени и залога"),
        ],
        functions: [
            ("Подлежащее", "В начале предложения без предлога, дальше сразу сказуемое: Measuring heat is necessary. Переводится существительным или инфинитивом."),
            ("Часть сказуемого", "После is: The best way is experimenting. После begin, go on, stop: She began working."),
            ("Прямое дополнение", "Сразу после глагола без предлога (require, involve, suggest, avoid, mind): She admits having missed this aspect."),
            ("Предложное дополнение", "После глагола с предлогом (succeed in, insist on, depend on, aim at): They succeeded in testing it."),
            ("Определение", "После существительного с of или for: an instrument for measuring pressure. Отвечает на вопрос «какой?»."),
            ("Обстоятельство", "Всегда после предлога: by — образа действия, on/after/before/in — времени, for — цели, without — «не + деепричастие», instead of — «вместо того чтобы»."),
        ],
        extra: [
            ("Как отличить", [
                ("Герундий", "Перед ним предлог или his, Newton's; после него прямое дополнение без предлога; определяется наречием; есть формы времени и залога."),
                ("Отглагольное существительное", "Перед ним артикль или прилагательное, после него дополнение с of, может стоять во множественном числе (buildings)."),
                ("Причастие I", "Отвечает на вопрос «какой?» или переводится деепричастием без предлога. Герундий-обстоятельство всегда с предлогом."),
            ]),
            ("Герундиальный оборот", [
                ("Строение", "(Предлог) + притяжательное местоимение или существительное (в притяжательном или общем падеже) + герундий: of their finishing, on the committee's postponing."),
                ("Перевод", "Придаточным: слово перед герундием — подлежащее, герундий — сказуемое. Без предлога в начале — «То, что…»; know of — «что…»; insist on — «на том, чтобы…»; because of — «из-за того, что…»."),
                ("Время", "Indefinite — то же время, что у главного глагола; Perfect — действие было раньше; Passive — действие совершают над подлежащим."),
            ]),
        ]
    )
}

struct TheoryView: View {
    @Environment(Store.self) private var store
    @State private var confirmReset = false

    var body: some View {
        let theory = Theory.of(store.moduleID)
        NavigationStack {
            List {
                Section { ModulePicker() }
                Section(theory.formsTitle) {
                    ForEach(theory.forms, id: \.0) { f in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(f.0).font(.headline)
                                Spacer()
                                Text(f.2).italic().foregroundStyle(.tint)
                            }
                            Text(f.1).font(.subheadline)
                            Text(f.3).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Функции") { rows(theory.functions) }
                ForEach(theory.extra, id: \.0) { section in
                    Section(section.0) { rows(section.1) }
                }
                Section {
                    Button("Сбросить прогресс", role: .destructive) { confirmReset = true }
                }
            }
            .navigationTitle("Теория")
            .confirmationDialog("Сбросить весь прогресс?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Сбросить", role: .destructive) { store.reset() }
            }
        }
    }

    private func rows(_ items: [(String, String)]) -> some View {
        ForEach(items, id: \.0) { f in
            VStack(alignment: .leading, spacing: 4) {
                Text(f.0).font(.headline)
                Text(f.1).font(.subheadline)
            }
        }
    }
}
