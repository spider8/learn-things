import Foundation
import Testing
@testable import SQLCore
import LearnCore

/// The Schema read from the catalog, the glossary of the English reader and the grader's caveats,
/// against the real database.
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
            return (try SchemaCatalog.tables(c, schema: "c05"), try SchemaCatalog.detail(c, schema: "public", table: "order_items"),
                    try SchemaCatalog.tables(c, schema: "public"))
        }
        #expect(chapter.first { $0.name == "goals" }?.columns == ["month", "state", "goal"])
        #expect(items.columns.prefix(2).map(\.key) == ["PK, FK → orders", "PK, FK → products"])
        #expect(store.map(\.name) == Self.shared.info.storeTables.map(\.name).sorted())
        #expect(store.allSatisfy { $0.rows > 0 && $0.bytes > 0 })
    }

    /// Every explained text exists in the data.
    @Test func theGlossaryCoversTheStore() async throws {
        let c = try Self.shared.connect("teste")
        try await c.perform { c in
            for table in Self.shared.info.storeTables {
                for (column, values) in StoreGlossary.values(of: table.name) {
                    let texts = switch column {
                    case "tags": "SELECT unnest(tags) FROM public.products"
                    case "attributes": "SELECT unnest(ARRAY[key, value]) FROM public.products, jsonb_each_text(attributes)"
                    default: "SELECT \(column) FROM public.\(table.name)"
                    }
                    let found = Set(try c.execNow(texts).result.rows.compactMap { $0[0] })
                    #expect(Set(values.map(\.text)).subtracting(found).isEmpty, "\(table.name).\(column)")
                    // A product name may already be in English; these are all explained.
                    if ["status", "method", "department", "coupon", "comment"].contains(column) || table.name == "categories" {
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
        let renamed = try await check("SELECT id, coalesce(nullif(concat_ws('/', city, state), ''), 'desconhecido') AS place FROM customers")
        #expect(renamed.ok)
        #expect(renamed.note?.contains("\"location\" em vez de \"place\"") == true)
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
