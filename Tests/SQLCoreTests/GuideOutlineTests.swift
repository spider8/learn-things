import Foundation
import Testing
import LearnCore
import SQLCore

/// The Welcome screen counts the guide's exercises without decoding the text: it must give the same
/// ids, in the same order, as the loaded guide, including the ones inside a callout.
@Test(arguments: AppLanguage.allCases)
func guideExerciseIDsMatchTheLoadedGuide(_ language: AppLanguage) throws {
    let content = ResourceLocator.content(language)
    let guide = try Guide.load(from: content)
    let ids = try Guide.exerciseIDs(from: content)
    #expect(ids == guide.chapters.flatMap { $0.exercises.map(\.id) })
    #expect(!ids.isEmpty)
}

/// The catalog shows the tables of every chapter. A query that looks for `relname = 'x'` without
/// naming the schema also returns another chapter's `x`, if that chapter has been opened.
@Test func catalogQueriesSayTheSchema() throws {
    struct Setups: Decodable { let setups: [String: String] }
    let folder = ResourceLocator.content(.pt)
    let setups = try JSONDecoder().decode(Setups.self, from: Data(contentsOf: folder.deletingLastPathComponent().appending(path: "database.json"))).setups
    let created = setups.mapValues { sql in Set(sql.matches(of: /CREATE (?:UNLOGGED )?TABLE (?:IF NOT EXISTS )?(\w+)/).map { String($0.1) }) }

    let guide = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: folder.appending(path: "guide.json"))) as? [String: Any])
    var found: [String] = []
    func search(_ value: Any, chapter: String, id: String) {
        if let list = value as? [Any] { list.forEach { search($0, chapter: chapter, id: id) } }
        guard let block = value as? [String: Any] else { return }
        let id = block["id"] as? String ?? id
        for (key, value) in block {
            guard let sql = value as? String, ["sql", "solution", "starter", "verify", "code"].contains(key) else { search(value, chapter: chapter, id: id); continue }
            guard !sql.contains(/schemaname|relnamespace|nspname|regclass/) else { continue }
            let names = sql.matches(of: /relname\s*(?:=|IN)\s*\(?((?:'\w+'[,\s]*)+)/).flatMap { $0.1.matches(of: /\w+/).map { String($0.0) } }
            let elsewhere = names.filter { name in created.contains { $0.key != chapter && $0.value.contains(name) } }
            if !elsewhere.isEmpty { found.append("\(id): \(elsewhere.joined(separator: ", "))") }
        }
    }
    for chapter in guide["chapters"] as? [[String: Any]] ?? [] {
        search(chapter, chapter: chapter["id"] as? String ?? "", id: "")
    }
    #expect(found == [])
}
