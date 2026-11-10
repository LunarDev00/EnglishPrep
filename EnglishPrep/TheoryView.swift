import SwiftUI

struct TheoryView: View {
    @Environment(Store.self) private var store
    @AppStorage("module") private var module = 3
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ModulePicker(modules: store.modules, selection: $module)
                }
                Section("Разделы") {
                    let chapters = store.theory.filter { $0.module == module }
                    if chapters.isEmpty { EmptyHint() }
                    ForEach(chapters) { chapter in
                        NavigationLink(chapter.title) { TheoryChapterView(chapter: chapter) }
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

struct TheoryChapterView: View {
    let chapter: TheoryChapter

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(chapter.title).font(.title2.bold())
                ForEach(chapter.blocks.indices, id: \.self) { i in
                    block(chapter.blocks[i])
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .navigationTitle(chapter.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func block(_ b: TheoryBlock) -> some View {
        switch b.kind {
        case .text:
            Text(markdown(b.text ?? ""))
        case .bullet:
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("•").foregroundStyle(.tint)
                Text(markdown(b.text ?? ""))
            }
        case .table:
            TheoryTable(header: b.header ?? [], rows: b.rows ?? [])
        }
    }
}

/// Таблица на узком экране: каждая строка — карточка, первая ячейка — заголовок,
/// остальные подписаны названием своего столбца.
struct TheoryTable: View {
    let header: [String]
    let rows: [[String]]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(rows.indices, id: \.self) { r in
                let row = rows[r]
                VStack(alignment: .leading, spacing: 6) {
                    if let first = row.first, !first.isEmpty {
                        Text(markdown(first)).font(.headline)
                    }
                    ForEach(Array(row.indices.dropFirst()), id: \.self) { c in
                        VStack(alignment: .leading, spacing: 2) {
                            if c < header.count, !header[c].isEmpty {
                                Text(header[c]).font(.caption).foregroundStyle(.secondary)
                            }
                            Text(markdown(row[c])).font(.subheadline)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }
}
