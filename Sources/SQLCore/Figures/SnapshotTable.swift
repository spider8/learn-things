/// Uma tabela no estilo do Iceberg: arquivos que nunca mudam, listas de arquivos, e um ponteiro para a lista atual.
package struct SnapshotTable: Sendable {
    package enum Story: CaseIterable, Sendable { case life, race }

    package struct File: Hashable, Sendable {
        package let name: String
        /// Os pedidos dentro dele. Num arquivo de deleção, os que não valem mais.
        package let rows: [Int]
        package var deletes = false
    }
    package struct Snapshot: Hashable, Sendable { package let id: Int, files: [String] }

    package struct Moment: Sendable, Equatable {
        package var files: [File] = []
        package var snapshots: [Snapshot] = []
        package var current = 1
        /// Uma lista já escrita que ainda não foi confirmada, e de quem é.
        package var drafts: [String: Snapshot] = [:]
        package var refused: String?

        /// As linhas que se leem num snapshot: as dos arquivos dele, menos as que ele manda descartar.
        package func rows(in id: Int) -> [Int] {
            guard let list = snapshots.first(where: { $0.id == id }) else { return [] }
            let mine = files.filter { list.files.contains($0.name) }
            let gone = Set(mine.filter(\.deletes).flatMap(\.rows))
            return mine.filter { !$0.deletes }.flatMap(\.rows).filter { !gone.contains($0) }.sorted()
        }
        /// Os arquivos que nenhuma lista cita.
        package var orphans: Set<String> { Set(files.map(\.name)).subtracting(snapshots.flatMap(\.files)).subtracting(drafts.values.flatMap(\.files)) }
    }

    package let moments: [Moment]

    package init(_ story: Story) {
        var now = Moment(files: [File(name: "a", rows: [1, 2, 3]), File(name: "b", rows: [4, 5, 6])], snapshots: [Snapshot(id: 1, files: ["a", "b"])])
        var all = [now]
        func step(_ change: (inout Moment) -> Void) { change(&now); all.append(now) }
        func commit(_ files: [String]) { now.snapshots.append(Snapshot(id: now.current + 1, files: files)); now.current += 1 }
        switch story {
        case .life:
            step { $0.files.append(File(name: "c", rows: [7, 8])); $0.drafts["A"] = Snapshot(id: 2, files: ["a", "b", "c"]) }
            now.drafts = [:]; commit(["a", "b", "c"]); all.append(now)
            now.files.append(File(name: "b2", rows: [4, 6])); commit(["a", "b2", "c"]); all.append(now)
            now.files.append(File(name: "d", rows: [2], deletes: true)); commit(["a", "b2", "c", "d"]); all.append(now)
            step { $0.snapshots.removeAll { $0.id < 4 } }
            step { moment in let orphans = moment.orphans; moment.files.removeAll { orphans.contains($0.name) } }
        case .race:
            step {
                $0.files += [File(name: "c", rows: [7, 8]), File(name: "d", rows: [9])]
                $0.drafts = ["A": Snapshot(id: 2, files: ["a", "b", "c"]), "B": Snapshot(id: 2, files: ["a", "b", "d"])]
            }
            now.drafts["A"] = nil; commit(["a", "b", "c"]); all.append(now)
            step { $0.refused = "B" }
            step { $0.refused = nil; $0.drafts["B"] = Snapshot(id: 3, files: ["a", "b", "c", "d"]) }
            now.drafts = [:]; commit(["a", "b", "c", "d"]); all.append(now)
        }
        moments = all
    }
}
