import Foundation
import JavaScriptCore
import LearnCore
import PieceCore

/// Desenha as cenas do curso no JavaScriptCore: as peças de referência, as do aluno no lugar das
/// que ele já fez, e `draw` por cima. O contexto e o cache só vivem na fila serial do PieceRunner.
package final class ProjectionEngine: @unchecked Sendable {
    package let pieces: PieceRunner
    private let scripts: [PieceScript]
    private var cached: (files: [MinePiece], context: JSContext)?

    package init(sources: ProjectionSources) {
        scripts = sources.scripts + sources.scene
        pieces = PieceRunner(sucrase: sources.sucrase, references: sources.scripts, harness: sources.harness)
    }

    /// O quadro de uma cena. `dark` escolhe a paleta: a tela segue a aparência do sistema, e o SVG
    /// exportado sai sempre na clara.
    package func frame(_ scene: LabScene, mine: [MinePiece], language: AppLanguage, dark: Bool = false) async throws -> Drawing {
        try await pieces.perform { () -> Result<Drawing, Error> in
            Result { try self.render(scene, mine, language, dark) }
        }.get()
    }

    /// O valor de uma expressão no contexto da cena, em JSON. É por aqui que os testes conferem as
    /// contas que não são peças do aluno, como a transição do mapa ao globo.
    package func evaluate(_ expression: String, mine: [MinePiece] = [], language: AppLanguage = .en) async throws -> JSONValue {
        try await pieces.perform { () -> Result<JSONValue, Error> in
            Result {
                let context = try self.context(for: mine, language)
                let timer = Watchdog(context: context)
                timer.arm(seconds: PieceRunner.testTimeLimit)
                defer { timer.disarm() }
                let result = context.evaluateScript("JSON.stringify((\(expression)) ?? null)")
                if let error = context.exception {
                    context.exception = nil
                    throw EngineFailure.message(String(describing: error))
                }
                guard !timer.fired, let text = result?.toString() else { throw EngineFailure.noContext }
                return try JSONDecoder().decode(JSONValue.self, from: Data(text.utf8))
            }
        }.get()
    }

    /// O contexto com as peças de referência, as do aluno por cima e a cena. Fica guardado
    /// enquanto as peças do aluno forem as mesmas.
    private func context(for files: [MinePiece], _ lang: AppLanguage) throws -> JSContext {
        if let cached, cached.files == files { return cached.context }
        guard let context = JSContext(virtualMachine: JSVirtualMachine()) else { throw EngineFailure.noContext }
        for script in scripts { try pieces.load(script, into: context) }
        if !files.isEmpty { try install(files, in: context, language: lang) }
        cached = (files, context)
        return context
    }

    private func render(_ scene: LabScene, _ files: [MinePiece], _ lang: AppLanguage, _ dark: Bool) throws -> Drawing {
        let context = try context(for: files, lang)
        let json = String(decoding: try JSONEncoder().encode(scene), as: UTF8.self)
        let timer = Watchdog(context: context)
        timer.arm(seconds: PieceRunner.testTimeLimit)
        defer { timer.disarm() }
        // Uma peça que lança no meio do desenho volta como texto, para a tela dizer qual foi o erro.
        let script = """
        (function () {
          try { return JSON.stringify(draw(\(json), \(lang == .pt), \(dark))); }
          catch (error) { return '!' + String((error && error.message) || error); }
        })()
        """
        let result = context.evaluateScript(script)
        context.exception = nil
        guard !timer.fired, let value = result?.isString == true ? result?.toString() : nil, value.utf8.count < 4_000_000 else {
            cached = nil
            throw EngineFailure.message(lang.t("Drawing took too long. Check the pieces in use.", "O desenho demorou demais. Confira as peças em uso."))
        }
        if value.hasPrefix("!") {
            throw EngineFailure.message(lang.t("A piece failed while drawing: ", "Uma peça falhou ao desenhar: ") + value.dropFirst())
        }
        guard let drawing = try? JSONDecoder().decode(Drawing.self, from: Data(value.utf8)), drawing.isValid else {
            throw EngineFailure.message(lang.t(
                "A piece returned something that is not a coordinate, so nothing was drawn. Check the pieces in use.",
                "Uma peça devolveu algo que não é uma coordenada, e nada foi desenhado. Confira as peças em uso."))
        }
        return drawing
    }

    // Só entram as funções que o checkpoint declara. Um arquivo sem uma delas não pode ficar com
    // o crédito da implementação de referência.
    private func install(_ files: [MinePiece], in context: JSContext, language: AppLanguage) throws {
        let names = try pieces.exportedNames()
        context.evaluateScript("var __user = [];")
        let timer = Watchdog(context: context)
        for (index, piece) in files.enumerated() {
            let js = try pieces.strip(piece.file, language: language).get()
            let quiet = "{log(){},info(){},debug(){},warn(){},error(){}}"
            let wrapper = PieceRunner.wrap(js, names: names, console: quiet)
            let swaps = piece.names.filter(names.contains).map { name in
                let value = "__user[\(index)].\(name)"
                let missing = language.t("Define", "Defina") + " " + name
                return """
                if (typeof \(value) !== 'function' || \(value) === __reference.\(name)) throw Error(\(PieceRunner.jsString(missing)));
                \(name) = \(value);
                """
            }
            timer.arm(seconds: PieceRunner.testTimeLimit)
            defer { timer.disarm() }
            context.evaluateScript(([wrapper] + swaps).joined(separator: "\n"), withSourceURL: URL(string: "user/\(piece.file.name).ts"))
            if timer.fired {
                throw EngineFailure.message(language.t("Time limit loading ", "Tempo esgotado ao carregar ") + piece.file.name)
            }
            if let error = context.exception { throw PieceRunner.compileError(error, file: piece.file.name, language: language) }
        }
    }
}
