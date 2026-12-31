import Foundation
import Testing
@testable import LearnCore

struct LanguageTests {
    private func defaults(_ values: [String: String]) -> UserDefaults {
        let suite = NSTemporaryDirectory() + "learn-things-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        for (key, value) in values { defaults.set(value, forKey: key) }
        return defaults
    }

    @Test func listsReadLikeASentence() {
        #expect(AppLanguage.pt.list([]) == "" && AppLanguage.pt.list(["a"]) == "a" && AppLanguage.en.list(["a", "b"]) == "a and b")
        #expect(AppLanguage.pt.list(["a", "b", "c"]) == "a, b e c")
    }

    @Test func systemLanguagePicksPortugueseFromAnyRegion() {
        #expect(AppLanguage.resolve(defaults: defaults([:]), preferred: ["pt-BR", "en-US"]) == .pt)
        #expect(AppLanguage.resolve(defaults: defaults([:]), preferred: ["pt-PT"]) == .pt)
        #expect(AppLanguage.resolve(defaults: defaults([:]), preferred: ["pt"]) == .pt)
        #expect(AppLanguage.resolve(defaults: defaults([:]), preferred: ["en-BR", "pt-BR"]) == .en)
        #expect(AppLanguage.resolve(defaults: defaults([:]), preferred: ["es-ES"]) == .en)
        #expect(AppLanguage.resolve(defaults: defaults([:]), preferred: []) == .en)
    }

    @Test func argumentBeatsSavedChoiceWhichBeatsSystem() {
        #expect(AppLanguage.resolve(defaults: defaults(["appLanguage": "en"]), preferred: ["pt-BR"]) == .en)
        let saved = defaults(["appLanguage": "en", "lang": "PT"])
        #expect(AppLanguage.resolve(launch: LaunchOptions(defaults: saved).language, defaults: saved, preferred: ["en"]) == .pt)
        let unknown = defaults(["lang": "fr"])
        #expect(AppLanguage.resolve(launch: LaunchOptions(defaults: unknown).language, defaults: unknown, preferred: ["pt-BR"]) == .pt)
    }

    /// A test that opens a course without saying where it keeps progress doesn't reach the learner's.
    @Test func theTestsNeverReachTheStudentsFolder() {
        for course in CourseID.allCases {
            #expect(LearnResources.supportDirectory(for: course).path.hasPrefix(FileManager.default.temporaryDirectory.path))
        }
    }

    @Test func legacyProgressIsCopiedOnceAndNeverMoved() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let legacy = root.appendingPathComponent("legacy")
        let old = legacy.appendingPathComponent(CourseID.rust.legacySupportFolder!)
        try FileManager.default.createDirectory(at: old.appendingPathComponent("pgdata"), withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: old.appendingPathComponent("progresso.json"))
        try Data("x".utf8).write(to: old.appendingPathComponent("postgres.log"))
        let target = root.appendingPathComponent("new/rust")

        #expect(LearnResources.importLegacyProgress(for: .rust, from: legacy, to: target) == ["progresso.json"])
        #expect(FileManager.default.fileExists(atPath: old.appendingPathComponent("progresso.json").path))
        #expect(!FileManager.default.fileExists(atPath: target.appendingPathComponent("pgdata").path))
        // A second time doesn't overwrite what the course has already saved here.
        #expect(LearnResources.importLegacyProgress(for: .rust, from: legacy, to: target).isEmpty)
    }

    @Test func legacyProgressIgnoresAFolderWithoutProgress() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let old = root.appendingPathComponent("legacy").appendingPathComponent(CourseID.sql.legacySupportFolder!)
        try FileManager.default.createDirectory(at: old, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: old.appendingPathComponent("progresso.json"))
        // The SQL server may have created the folder before the course was first opened.
        let target = root.appendingPathComponent("new/sql")
        try FileManager.default.createDirectory(at: target.appendingPathComponent("run"), withIntermediateDirectories: true)

        #expect(LearnResources.importLegacyProgress(for: .sql, from: root.appendingPathComponent("legacy"), to: target) == ["progresso.json"])
    }
}
