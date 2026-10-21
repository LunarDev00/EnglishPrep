import SwiftUI

struct TheoryView: View {
    @Environment(Store.self) private var store
    @State private var confirmReset = false

    private let forms: [(String, String, String, String)] = [
        ("PI Indef. Active", "Participle I, действительный залог", "writing", "одновременность"),
        ("PI Indef. Passive", "Participle I, страдательный залог", "being written", "одновременность"),
        ("PI Perfect Active", "Perfect Participle, действительный", "having written", "предшествование"),
        ("PI Perfect Passive", "Perfect Participle, страдательный", "having been written", "предшествование"),
        ("PII", "Participle II (только страдательный)", "written", "действие над предметом"),
    ]

    private let functions: [(String, String)] = [
        ("Определение", "Стоит перед существительным или после него, отвечает на вопрос «какой?». Переводится причастием (-ущ-/-ющ-, -ащ-/-ящ-, -нн-, -м-) или придаточным «который…»."),
        ("Обстоятельство", "Времени, причины, условия, образа действия, уступки. Переводится деепричастием (-я, -в), придаточным предложением или оборотом «при…»."),
        ("НПО", "Независимый причастный оборот: у причастия свой «подлежащий». В начале предложения — «когда, так как, после того как, если». В конце — «и, а, но, причём, при этом»."),
        ("Часть сказуемого", "Причастие входит в форму глагола: Continuous (is writing), Perfect (has written), Passive (is written)."),
    ]

    var body: some View {
        NavigationStack {
            List {
                Section("Формы причастия") {
                    ForEach(forms, id: \.0) { f in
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
                Section("Функции") {
                    ForEach(functions, id: \.0) { f in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(f.0).font(.headline)
                            Text(f.1).font(.subheadline)
                        }
                    }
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
}
