import Foundation
import LearnCore

/// A file open in the Playground (`main.rs`, an extra module or `Cargo.toml`).
public struct PlaygroundFile: Identifiable, Codable, Hashable, Sendable {
    public var name: String
    public var content: String

    public var id: String { name }

    public init(name: String, content: String) {
        self.name = name
        self.content = content
    }
}

/// How the Playground compiles and runs the current project.
public enum PlaygroundEngine: String, Codable, CaseIterable, Sendable {
    case rustc
    case cargo

    public func label(_ language: AppLanguage) -> String {
        switch self {
        case .rustc: "rustc"
        case .cargo: "Cargo"
        }
    }
}

/// Build profile: debug (fast, detects overflows) or optimized (real measurements).
public enum BuildProfile: String, Codable, CaseIterable, Sendable {
    case debug
    case release

    public func label(_ language: AppLanguage) -> String {
        switch self {
        case .debug: language.t("Debug", "Depuração")
        case .release: "Release"
        }
    }
}

/// The Playground's complete state: files, active tab, standard input, engine and profile.
public struct PlaygroundWorkspace: Codable, Hashable, Sendable {
    public var files: [PlaygroundFile]
    public var activeFile: String
    public var stdin: String
    public var engine: PlaygroundEngine
    public var profile: BuildProfile

    public init(
        files: [PlaygroundFile],
        activeFile: String = "main.rs",
        stdin: String = "",
        engine: PlaygroundEngine = .rustc,
        profile: BuildProfile = .debug
    ) {
        self.files = files
        self.activeFile = files.contains { $0.name == activeFile } ? activeFile : (files.first?.name ?? "main.rs")
        self.stdin = stdin
        self.engine = engine
        self.profile = profile
    }

    public static func single(
        _ code: String,
        stdin: String = "",
        engine: PlaygroundEngine = .rustc,
        profile: BuildProfile = .debug
    ) -> PlaygroundWorkspace {
        var files = [PlaygroundFile(name: "main.rs", content: code)]
        if engine == .cargo {
            files.append(PlaygroundFile(name: "Cargo.toml", content: defaultCargoToml))
        }
        return PlaygroundWorkspace(files: files, activeFile: "main.rs", stdin: stdin, engine: engine, profile: profile)
    }

    public static let defaultCargoToml = """
    [package]
    name = "playground"
    version = "0.1.0"
    edition = "\(RustToolchain.edition)"

    [dependencies]

    """

    public var mainCode: String {
        files.first { $0.name == "main.rs" }?.content ?? files.first?.content ?? ""
    }

    public var activeCode: String {
        get { files.first { $0.name == activeFile }?.content ?? mainCode }
        set {
            if let i = files.firstIndex(where: { $0.name == activeFile }) {
                files[i].content = newValue
            }
        }
    }

    public var cargoToml: String {
        files.first { $0.name == "Cargo.toml" }?.content ?? Self.defaultCargoToml
    }

    /// Ensures `Cargo.toml` is present when the engine is Cargo.
    public mutating func ensureCargoManifest() {
        if !files.contains(where: { $0.name == "Cargo.toml" }) {
            files.append(PlaygroundFile(name: "Cargo.toml", content: Self.defaultCargoToml))
        }
    }

    /// True if `Cargo.toml` declares any crate under `[dependencies]` or related tables.
    public var hasExternalDependencies: Bool {
        var inDeps = false
        for raw in cargoToml.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.split(separator: "#", maxSplits: 1).first?.trimmingCharacters(in: .whitespaces) ?? ""
            if line.isEmpty { continue }
            if line.hasPrefix("[") {
                inDeps = line.contains("dependencies")
                continue
            }
            if inDeps, line.contains("=") { return true }
        }
        return false
    }

    /// Whether the typed name, with or without `.rs`, is that of an open file. `main` counts here,
    /// not among the invalid ones.
    public func hasModule(named raw: String) -> Bool {
        var name = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !name.hasSuffix(".rs") { name += ".rs" }
        return files.contains { $0.name == name }
    }

    /// A valid name for an additional `.rs` module in the Playground (no subfolders or collisions).
    public static func sanitizeModuleFileName(_ raw: String) -> String? {
        var name = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if name.hasSuffix(".rs") { name = String(name.dropLast(3)) }
        guard !name.isEmpty,
              name != "main",
              name.wholeMatch(of: /[a-z_][a-z0-9_]*/) != nil else { return nil }
        return name + ".rs"
    }

    /// Writes the current project to a directory ready for `cargo run` and `cargo test`.
    public func writeCargoProject(to directory: URL) throws {
        let fm = FileManager.default
        let src = directory.appendingPathComponent("src", isDirectory: true)
        try fm.createDirectory(at: src, withIntermediateDirectories: true)
        try cargoToml.write(to: directory.appendingPathComponent("Cargo.toml"), atomically: true, encoding: .utf8)
        for file in files where file.name != "Cargo.toml" {
            let safeName = URL(fileURLWithPath: file.name).lastPathComponent
            guard !safeName.isEmpty, safeName != ".", safeName != ".." else { continue }
            try file.content.write(to: src.appendingPathComponent(safeName), atomically: true, encoding: .utf8)
        }
    }
}

/// An interactive experiment ready to open in the Playground.
public struct PlaygroundExperiment: Identifiable, Hashable, Sendable {
    public enum Category: String, CaseIterable, Identifiable, Codable, Sendable {
        case basics
        case memory
        case compare
        case cargo
        case projects

        public var id: String { rawValue }

        public func title(_ language: AppLanguage) -> String {
            switch self {
            case .basics: language.t("Basics & stdin", "Básicos e stdin")
            case .memory: language.t("Memory & allocation", "Memória e alocação")
            case .compare: language.t("Compare implementations", "Comparar implementações")
            case .cargo: language.t("Multi-file & Cargo", "Múltiplos arquivos e Cargo")
            case .projects: language.t("Practical projects", "Projetos práticos")
            }
        }

        public var symbol: String {
            switch self {
            case .basics: "play.rectangle"
            case .memory: "memorychip"
            case .compare: "gauge.with.dots.needle.67percent"
            case .cargo: "shippingbox"
            case .projects: "hammer"
            }
        }
    }

    public let id: String
    public let category: Category
    public let title: String
    public let summary: String
    public let workspace: PlaygroundWorkspace
    public let expectPanic: Bool

    public init(
        id: String,
        category: Category,
        title: String,
        summary: String,
        workspace: PlaygroundWorkspace,
        expectPanic: Bool = false
    ) {
        self.id = id
        self.category = category
        self.title = title
        self.summary = summary
        self.workspace = workspace
        self.expectPanic = expectPanic
    }
}

extension PlaygroundExperiment {
    public enum LoadError: Error, CustomStringConvertible {
        case empty
        case missingMain(String)
        case unexpectedFile(String, String)

        public var description: String {
            switch self {
            case .empty: "playground/index.json lists no experiments"
            case .missingMain(let id): "playground/\(id): main.rs is missing"
            case .unexpectedFile(let id, let name): "playground/\(id)/\(name): only .rs files, Cargo.toml and stdin.txt belong in a project"
            }
        }
    }

    /// Reads `<idioma>/playground`: `index.json` gives the order, category, title and summary of
    /// each experiment, and the folder with its id has the project files as the learner sees them.
    /// A folder with `Cargo.toml` is a Cargo project; `stdin.txt` goes to the Input tab. The first
    /// on the list is the project the Playground starts with.
    public static func load(_ language: AppLanguage, from resources: URL = LearnResources.directory(for: .rust)) throws -> [PlaygroundExperiment] {
        let folder = resources.appendingPathComponent(language.rawValue).appendingPathComponent("playground")
        let entries = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: folder.appendingPathComponent("index.json")))
        guard !entries.isEmpty else { throw LoadError.empty }
        return try entries.map { try $0.experiment(in: folder.appendingPathComponent($0.id)) }
    }

    private struct Entry: Decodable {
        let id: String
        let category: Category
        let title: String
        let summary: String
        let profile: BuildProfile?
        let expectPanic: Bool?

        func experiment(in folder: URL) throws -> PlaygroundExperiment {
            let names = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
                .map(\.lastPathComponent)
            if let stray = names.first(where: { !$0.hasSuffix(".rs") && $0 != "Cargo.toml" && $0 != "stdin.txt" }) {
                throw LoadError.unexpectedFile(id, stray)
            }
            guard names.contains("main.rs") else { throw LoadError.missingMain(id) }
            // The tabs follow the usual order: main.rs, the other modules and Cargo.toml last.
            let modules = names.filter { $0.hasSuffix(".rs") && $0 != "main.rs" }.sorted()
            let cargo = names.contains("Cargo.toml")
            func read(_ name: String) throws -> String {
                try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
            }
            let files = try (["main.rs"] + modules + (cargo ? ["Cargo.toml"] : [])).map { PlaygroundFile(name: $0, content: try read($0)) }
            return PlaygroundExperiment(
                id: id,
                category: category,
                title: title,
                summary: summary,
                workspace: PlaygroundWorkspace(
                    files: files,
                    stdin: names.contains("stdin.txt") ? try read("stdin.txt") : "",
                    engine: cargo ? .cargo : .rustc,
                    profile: profile ?? .debug
                ),
                expectPanic: expectPanic ?? false
            )
        }
    }
}
