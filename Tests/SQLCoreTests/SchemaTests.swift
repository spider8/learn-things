import Foundation
import Testing
@testable import SQLCore
import LearnCore

/// O Esquema lido do catálogo, o glossário do leitor em inglês e as ressalvas do corretor, contra o
/// banco de verdade.
extension DatabaseTests {
    @Test func chapterTablesAreReadFromTheCatalog() async throws {
        let c = try Self.shared.connect("teste")
        let (chapter, items, store) = try await c.perform { c in
            for schema in ["public"] + Self.shared.info.setups.keys.sorted() {
                let tables = try SchemaCatalog.tables(c, schema: schema)
                #expect(!tables.isEmpty, "\(schema)")
                for table in tables {
                    let detail = try SchemaCatalog.detail(c, schema: schema, table: table.name)
                    #expect(detail.columns.count == table.columns.count, "\(schema).\(table.name)")
                    _ = try SchemaCatalog.sample(c, schema: schema, table: table.name)
                    let run = try ScriptRunner.run(c, SchemaCatalog.select(table, in: schema))
                    #expect(run.error == nil, "\(schema).\(table.name)")
                }
            }
            return (try SchemaCatalog.tables(c, schema: "c05"), try SchemaCatalog.detail(c, schema: "public", table: "itens_pedido"),
                    try SchemaCatalog.tables(c, schema: "public"))
        }
        #expect(chapter.first { $0.name == "metas" }?.columns == ["mes", "uf", "meta"])
        #expect(items.columns.prefix(2).map(\.key) == ["PK, FK → pedidos", "PK, FK → produtos"])
        #expect(store.map(\.name) == Self.shared.info.storeTables.map(\.name).sorted())
        #expect(store.allSatisfy { $0.rows > 0 && $0.bytes > 0 })
    }

    /// Toda coluna da loja que não é inglês tem significado, e todo texto explicado existe nos dados.
    @Test func theGlossaryCoversTheStore() async throws {
        let same: Set = ["id", "email", "status", "tags"]
        for table in Self.shared.info.storeTables {
            #expect(StoreGlossary.table(table.name) != nil, "\(table.name)")
            for column in table.columns where !same.contains(column.name) {
                #expect(StoreGlossary.column(column.name) != nil, "\(table.name).\(column.name)")
            }
        }
        let c = try Self.shared.connect("teste")
        try await c.perform { c in
            for table in Self.shared.info.storeTables {
                for (column, values) in StoreGlossary.values(of: table.name) {
                    let texts = switch column {
                    case "tags": "SELECT unnest(tags) FROM public.produtos"
                    case "atributos": "SELECT unnest(ARRAY[key, value]) FROM public.produtos, jsonb_each_text(atributos)"
                    default: "SELECT \(column) FROM public.\(table.name)"
                    }
                    let found = Set(try c.execNow(texts).result.rows.compactMap { $0[0] })
                    #expect(Set(values.map(\.text)).subtracting(found).isEmpty, "\(table.name).\(column)")
                    // O nome de um produto pode já estar em inglês; estes são todos explicados.
                    if ["status", "metodo", "departamento", "cupom", "comentario"].contains(column) || table.name == "categorias" {
                        #expect(found.subtracting(values.map(\.text)).isEmpty, "\(table.name).\(column)")
                    }
                }
            }
        }
    }

    @Test func otherColumnNamesAreACaveat() async throws {
        let guide = try Guide.load(from: ResourceLocator.content(.pt))
        let exercise = try #require(guide.chapters.flatMap(\.exercises).first { $0.id == "c03-e3" })
        let c = try Self.grader(fresh: false)
        func check(_ code: String) async throws -> GuideVerdict {
            try await c.perform { c in try GuideGrader.check(c, exercise, code: code, searchPath: "c03, public", language: .pt) }
        }
        let renamed = try await check("SELECT id, coalesce(nullif(concat_ws('/', cidade, uf), ''), 'desconhecido') AS onde FROM clientes")
        #expect(renamed.ok)
        #expect(renamed.note?.contains("\"local\" em vez de \"onde\"") == true)
        let same = try await check(exercise.solution)
        #expect(same.ok && same.note == nil)
    }

    @Test func aPlanVerdictSaysThePlanCameLast() async throws {
        let guide = try Guide.load(from: ResourceLocator.content(.pt))
        let exercise = try #require(guide.chapters.flatMap(\.exercises).first { $0.check == .plan })
        let path = Self.searchPath(forChapter: String(exercise.id.prefix(3)))
        let c = try Self.grader(fresh: true)
        let verdict = try await c.perform { c in
            try GuideGrader.check(c, exercise, code: exercise.solution, searchPath: path, language: .pt)
        }
        #expect(verdict.ok && verdict.tail == .plan)
    }
}
