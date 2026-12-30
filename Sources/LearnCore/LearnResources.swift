import Foundation
import os

/// Onde estão o conteúdo dos cursos e o progresso do aluno.
public enum LearnResources {
    /// `Contents/Resources` no app montado; a pasta `Resources` do repositório nos testes e no
    /// `swift run`. Dentro dela, uma pasta por curso.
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

    /// O sucrase, que tira os tipos do TypeScript antes de rodar no JavaScriptCore. TCP e Parsers
    /// usam o mesmo, em `Resources/shared/js`.
    public static var sucrase: URL {
        root.appendingPathComponent("shared/js/sucrase.js")
    }

    /// O que a própria linguagem traz (textos, listas, mapas), para o autocomplete.
    static func typeScriptBuiltins(_ language: AppLanguage) -> URL {
        root.appendingPathComponent("shared/ts/builtins.\(language.rawValue).d.ts")
    }

    /// O conteúdo de um curso num idioma: `Resources/<curso>/<en|pt>`.
    public static func content(_ course: CourseID, _ language: AppLanguage) -> URL {
        directory(for: course).appendingPathComponent(language.rawValue)
    }

    static var repository: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // LearnCore
            .deletingLastPathComponent() // Sources
            .deletingLastPathComponent() // raiz
            .appendingPathComponent("Resources")
    }

    /// `~/Library/Application Support/LearnThings/<curso>`.
    public static func supportDirectory(for course: CourseID) -> URL {
        applicationSupport.appendingPathComponent("LearnThings").appendingPathComponent(course.rawValue)
    }

    /// `$TMPDIR/LearnThings/<nome>`: pastas de trabalho dos exercícios e arquivos que só duram
    /// uma execução. O sistema limpa a pasta temporária sozinho.
    public static func temporary(_ name: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("LearnThings").appendingPathComponent(name)
    }

    /// Com `-test`, o progresso vai para um arquivo temporário: a conferência não mexe no do aluno.
    public static func testProgressURL(for course: CourseID) -> URL {
        temporary("\(course.rawValue)-progress-\(UUID().uuidString).json")
    }

    /// Nos testes, uma pasta temporária: um que esquecia de pedir a dele gravava no progresso do aluno.
    static let applicationSupport = isTesting
        ? temporary("tests-\(ProcessInfo.processInfo.processIdentifier)")
        : FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]

    /// Os dois programas em que o `swift test` roda: o do Swift Testing e o do XCTest.
    private static let isTesting = ["swiftpm-testing-helper", "xctest"].contains(ProcessInfo.processInfo.processName)

    /// Enquanto um curso não tem progresso aqui, copia o que houver na pasta antiga dele. Copia,
    /// e não move: a pasta antiga fica como estava. Só arquivos `.json` do topo da pasta: bancos
    /// e registros (o `pgdata` do SQL) ficam onde estão. Basta um `.json` no destino para não
    /// copiar mais nada; outras coisas na pasta (o servidor do SQL) não contam.
    @discardableResult
    public static func importLegacyProgress(for course: CourseID, from legacyRoot: URL? = nil, to target: URL? = nil) -> [String] {
        let fm = FileManager.default
        // Sem pasta antiga, nada a importar. Nunca a raiz de Application Support: os .json soltos
        // de outros programas viriam junto.
        guard let folder = course.legacySupportFolder else { return [] }
        let source = (legacyRoot ?? applicationSupport).appendingPathComponent(folder)
        let destination = target ?? supportDirectory(for: course)
        let present = (try? fm.contentsOfDirectory(atPath: destination.path)) ?? []
        // Sem a pasta antiga não há o que importar, e isso é o normal.
        guard !present.contains(where: { $0.hasSuffix(".json") }), fm.fileExists(atPath: source.path) else { return [] }
        // Uma falha aqui não impede o curso de abrir, que começa do zero; fica no registro do
        // sistema para se saber por que o progresso antigo não veio.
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
