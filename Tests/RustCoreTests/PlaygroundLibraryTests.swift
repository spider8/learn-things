import Foundation
import Testing
@testable import RustCore
import LearnCore

/// The Playground experiments, read from `Resources/rust/<idioma>/playground`. That each one
/// compiles and runs is in `Runner.everyExperimentRunsCleanly`.
@Suite struct PlaygroundLibrary {
    @Test(arguments: AppLanguage.allCases) func loadsEveryExperiment(_ language: AppLanguage) throws {
        let experiments = try PlaygroundExperiment.load(language)
        #expect(experiments.count >= 16)
        #expect(Set(experiments.map(\.id)).count == experiments.count, "ids repetidos")
        for exp in experiments {
            #expect(!exp.title.isEmpty && !exp.summary.isEmpty, "\(exp.id): título ou resumo vazio")
            #expect(exp.workspace.files.first?.name == "main.rs", "\(exp.id)")
            #expect(exp.workspace.activeFile == "main.rs", "\(exp.id)")
        }
        // The Playground starts with the first one: a lone main.rs, compiled by rustc.
        let first = try #require(experiments.first)
        #expect(first.workspace == .single(first.workspace.mainCode))
    }

    /// The same experiments, in the same order and with the same shape. Modules may have a
    /// translated name (`estatisticas.rs` and `stats.rs`); `main.rs`, `lib.rs` and `Cargo.toml` may
    /// not.
    @Test func languagesHaveParity() throws {
        let pt = try PlaygroundExperiment.load(.pt)
        let en = try PlaygroundExperiment.load(.en)
        #expect(pt.map(\.id) == en.map(\.id))
        for (a, b) in zip(pt, en) {
            #expect(a.category == b.category, "\(a.id): categoria")
            #expect(a.expectPanic == b.expectPanic, "\(a.id): pânico")
            #expect(a.workspace.engine == b.workspace.engine, "\(a.id): motor")
            #expect(a.workspace.profile == b.workspace.profile, "\(a.id): perfil")
            #expect(a.workspace.stdin.isEmpty == b.workspace.stdin.isEmpty, "\(a.id): stdin")
            #expect(a.workspace.files.count == b.workspace.files.count, "\(a.id): arquivos")
            let fixed: Set = ["main.rs", "lib.rs", "Cargo.toml"]
            #expect(a.workspace.files.map(\.name).filter(fixed.contains) == b.workspace.files.map(\.name).filter(fixed.contains),
                    "\(a.id): arquivos")
        }
    }

    /// A `Cargo.toml` equal to the default leaves the project when the learner switches to rustc;
    /// with any other edit, it would be left behind.
    @Test(arguments: AppLanguage.allCases) func manifestsAreTheDefault(_ language: AppLanguage) throws {
        for exp in try PlaygroundExperiment.load(language) where exp.workspace.engine == .cargo {
            #expect(exp.workspace.cargoToml == PlaygroundWorkspace.defaultCargoToml, "\(language.rawValue)/\(exp.id)")
        }
    }

    @Test func missingContentThrows() throws {
        let root = try project(["main.rs": "fn main() {}\n"])
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(throws: (any Error).self) { try PlaygroundExperiment.load(.en, from: root) }
        #expect(throws: (any Error).self) { try PlaygroundExperiment.load(.pt, from: root.appendingPathComponent("nada")) }
    }

    @Test func readsAProjectFolder() throws {
        let root = try project([
            "main.rs": "fn main() {}\n", "util.rs": "pub fn a() {}\n", "calc.rs": "pub fn b() {}\n",
            "Cargo.toml": PlaygroundWorkspace.defaultCargoToml, "stdin.txt": "1\n2\n", ".DS_Store": "",
        ], profile: "release")
        defer { try? FileManager.default.removeItem(at: root) }
        let exp = try #require(try PlaygroundExperiment.load(.pt, from: root).first)
        #expect(exp.workspace.files.map(\.name) == ["main.rs", "calc.rs", "util.rs", "Cargo.toml"])
        #expect(exp.workspace.engine == .cargo)
        #expect(exp.workspace.profile == .release)
        #expect(exp.workspace.stdin == "1\n2\n")
        #expect(!exp.expectPanic)
    }

    @Test func refusesStrayFiles() throws {
        let noMain = try project(["lib.rs": ""])
        let stray = try project(["main.rs": "", "dados.csv": "a,b\n"])
        defer { for url in [noMain, stray] { try? FileManager.default.removeItem(at: url) } }
        #expect(throws: PlaygroundExperiment.LoadError.self) { try PlaygroundExperiment.load(.pt, from: noMain) }
        #expect(throws: PlaygroundExperiment.LoadError.self) { try PlaygroundExperiment.load(.pt, from: stray) }
    }

    /// A course folder with a single experiment, `teste`, in Portuguese.
    private func project(_ files: [String: String], profile: String? = nil) throws -> URL {
        let root = LearnResources.temporary("playground-tests/\(UUID().uuidString)")
        let folder = root.appendingPathComponent("pt/playground/teste")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, content) in files {
            try content.write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }
        let profileKey = profile.map { #", "profile": "\#($0)""# } ?? ""
        let index = #"[{"id": "teste", "category": "basics", "title": "Teste", "summary": "Um teste."\#(profileKey)}]"#
        try index.write(to: root.appendingPathComponent("pt/playground/index.json"), atomically: true, encoding: .utf8)
        return root
    }
}
