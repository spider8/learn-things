import Foundation
import os

/// Where the course content and the learner's progress are.
public enum LearnResources {
    /// `Contents/Resources` in the built app; the repository's `Resources` folder in tests and in
    /// `swift run`. Inside it, one folder per course.
    public static var root: URL {
        if let bundled = Bundle.main.resourceURL,
           FileManager.default.fileExists(atPath: bundled.appendingPathComponent(CourseID.tcp.rawValue).path) {
            return bundled
        }
        return repository
    }

    public static func directory(for course: CourseID) -> URL {
        root.appendingPathComponent(course.rawValue)
    }

    /// sucrase, which strips TypeScript types before running in JavaScriptCore. TCP and Parsers use
    /// the same one, in `Resources/shared/js`.
    public static var sucrase: URL {
        root.appendingPathComponent("shared/js/sucrase.js")
    }

    /// What the language itself brings (strings, lists, maps), for autocomplete.
    static func typeScriptBuiltins(_ language: AppLanguage) -> URL {
        root.appendingPathComponent("shared/ts/builtins.\(language.rawValue).d.ts")
    }

    /// A course's content in a language: `Resources/<curso>/<en|pt>`.
    public static func content(_ course: CourseID, _ language: AppLanguage) -> URL {
        directory(for: course).appendingPathComponent(language.rawValue)
    }

    static var repository: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // LearnCore
            .deletingLastPathComponent() // Sources
            .deletingLastPathComponent() // root
            .appendingPathComponent("Resources")
    }

    /// `~/Library/Application Support/LearnThings/<curso>`.
    public static func supportDirectory(for course: CourseID) -> URL {
        applicationSupport.appendingPathComponent("LearnThings").appendingPathComponent(course.rawValue)
    }

    /// `$TMPDIR/LearnThings/<nome>`: exercise working folders and files that only last one run. The
    /// system cleans the temporary folder on its own.
    public static func temporary(_ name: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("LearnThings").appendingPathComponent(name)
    }

    /// With `-test`, progress goes to a temporary file: the check doesn't touch the learner's.
    public static func testProgressURL(for course: CourseID) -> URL {
        temporary("\(course.rawValue)-progress-\(UUID().uuidString).json")
    }

    /// In tests, a temporary folder: one that forgot to ask for its own wrote into the learner's progress.
    static let applicationSupport = isTesting
        ? temporary("tests-\(ProcessInfo.processInfo.processIdentifier)")
        : FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]

    /// The two programs `swift test` runs in: Swift Testing's and XCTest's.
    private static let isTesting = ["swiftpm-testing-helper", "xctest"].contains(ProcessInfo.processInfo.processName)

    /// While a course has no progress here, copies whatever is in its old folder. It copies, and
    /// doesn't move: the old folder stays as it was. Only `.json` files at the top of the folder:
    /// databases and logs (SQL's `pgdata`) stay where they are. One `.json` at the destination is
    /// enough to copy nothing else; other things in the folder (the SQL server) don't count.
    @discardableResult
    public static func importLegacyProgress(for course: CourseID, from legacyRoot: URL? = nil, to target: URL? = nil) -> [String] {
        let fm = FileManager.default
        // No old folder, nothing to import. Never the root of Application Support: other programs'
        // loose .json files would come along.
        guard let folder = course.legacySupportFolder else { return [] }
        let source = (legacyRoot ?? applicationSupport).appendingPathComponent(folder)
        let destination = target ?? supportDirectory(for: course)
        let present = (try? fm.contentsOfDirectory(atPath: destination.path)) ?? []
        // Without the old folder there is nothing to import, and that is normal.
        guard !present.contains(where: { $0.hasSuffix(".json") }), fm.fileExists(atPath: source.path) else { return [] }
        // A failure here doesn't stop the course from opening, which starts from zero; it goes to
        // the system log to tell why the old progress didn't come.
        let files: [String]
        do {
            files = try fm.contentsOfDirectory(atPath: source.path).filter { $0.hasSuffix(".json") }.sorted()
            try fm.createDirectory(at: destination, withIntermediateDirectories: true)
        } catch {
            progressLog.error("importing \(course.rawValue, privacy: .public) progress: \(error.localizedDescription, privacy: .public)")
            return []
        }
        return files.filter { name in
            do {
                try fm.copyItem(at: source.appendingPathComponent(name), to: destination.appendingPathComponent(name))
                return true
            } catch {
                progressLog.error("importing \(course.rawValue, privacy: .public)/\(name, privacy: .public): \(error.localizedDescription, privacy: .public)")
                return false
            }
        }
    }
}

private let progressLog = Logger(subsystem: "local.learn.learn-things", category: "progress")
