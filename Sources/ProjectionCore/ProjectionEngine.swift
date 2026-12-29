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
        context.evaluateScript(Self.blame)
        if !files.isEmpty { try install(files, in: context, language: lang) }
        cached = (files, context)
        return context
    }

    private func render(_ scene: LabScene, _ files: [MinePiece], _ lang: AppLanguage, _ dark: Bool) throws -> Drawing {
        let context = try context(for: files, lang)
        let json = String(decoding: try JSONEncoder().encode(scene), as: UTF8.self)
        let timer = Watchdog(context: context)
        // Uma peça que lança no meio do desenho volta como texto, para a tela dizer qual foi o erro.
        func draw(checking: Bool) -> String? {
            timer.arm(seconds: PieceRunner.testTimeLimit)
            defer { timer.disarm() }
            let result = context.evaluateScript("""
            (function () {
              __running = -1; __suspect = null; __checking = \(checking);
              try { return JSON.stringify(draw(\(json), \(lang == .pt), \(dark))); }
              catch (error) { return '!' + String((error && error.message) || error); }
            })()
            """)
            context.exception = nil
            return !timer.fired && result?.isString == true ? result?.toString() : nil
        }
        guard let value = draw(checking: false), value.utf8.count < 4_000_000 else {
            let running = running(in: context, files)
            cached = nil
            throw EngineFailure.message(running.map {
                lang.t("The piece \($0) took too long while drawing and was stopped. Check what ends its loops.",
                       "A peça \($0) demorou demais no desenho e foi interrompida. Confira o que faz os laços dela terminarem.")
            } ?? lang.t("Drawing took too long. Check the pieces in use.", "O desenho demorou demais. Confira as peças em uso."))
        }
        if !value.hasPrefix("!"), let drawing = try? JSONDecoder().decode(Drawing.self, from: Data(value.utf8)), drawing.isValid {
            return drawing
        }
        // Quem lança pode ser só quem recebeu o valor ruim de outra peça: a segunda passada confere o que
        // cada uma devolve, e a primeira que devolve algo que não serve é a culpada.
        let culprit = running(in: context, files)
        if !files.isEmpty, draw(checking: true) != nil, let suspect = suspect(in: context, files, lang) {
            throw EngineFailure.message(suspect)
        }
        if timer.fired { cached = nil }
        if value.hasPrefix("!") {
            let error = JavaScriptErrors.engine(String(value.dropFirst()), language: lang)
            throw EngineFailure.message((culprit.map { lang.t("The piece \($0) failed while drawing: ", "A peça \($0) falhou ao desenhar: ") }
                ?? lang.t("A piece failed while drawing: ", "Uma peça falhou ao desenhar: ")) + error)
        }
        throw EngineFailure.message(lang.t(
            "A piece returned something that is not a coordinate, so nothing was drawn. Check the pieces in use.",
            "Uma peça devolveu algo que não é uma coordenada, e nada foi desenhado. Confira as peças em uso."))
    }

    /// O nome da peça do aluno que estava rodando quando o desenho parou.
    private func running(in context: JSContext, _ files: [MinePiece]) -> String? {
        let index = context.evaluateScript("__running").map { $0.isNumber ? Int($0.toInt32()) : -1 } ?? -1
        context.exception = nil
        return files.indices.contains(index) ? files[index].label : nil
    }

    private struct Suspect: Decodable {
        let index: Int
        let name: String
        let value: String
    }

    /// A primeira peça que devolveu algo que o desenho não sabe usar, onde a de referência devolve um valor bom.
    private func suspect(in context: JSContext, _ files: [MinePiece], _ lang: AppLanguage) -> String? {
        guard let text = context.evaluateScript("JSON.stringify(__suspect)")?.toString(),
              let found = try? JSONDecoder().decode(Suspect.self, from: Data(text.utf8)), files.indices.contains(found.index) else { return nil }
        let value = switch found.value {
        case "short": lang.t("a list with numbers missing", "uma lista com números a menos")
        case "other": lang.t("a value of another type", "um valor de outro tipo")
        default: found.value
        }
        let label = files[found.index].label
        return lang.t("In the piece \(label), \(found.name) returned \(value), and nothing was drawn.",
                      "Na peça \(label), \(found.name) devolveu \(value), e nada foi desenhado.")
    }

    /// Cada função do aluno marca a peça dela enquanto roda, e a marca fica onde estava se ela lança ou não
    /// termina. Com `__checking`, o que ela devolve é comparado, só no tipo, com o que a referência devolve
    /// para a mesma entrada, com as peças de referência todas no lugar.
    private static let blame = """
    var __running = -1, __checking = false, __suspect = null;
    function __pure(name, args) {
      const names = Object.keys(__reference), kept = names.map(key => globalThis[key]);
      names.forEach(key => (globalThis[key] = __reference[key]));
      try { return __reference[name](...args); } catch { return undefined; }
      finally { names.forEach((key, i) => (globalThis[key] = kept[i])); }
    }
    function __broken(value, expected) {
      if (expected === undefined || typeof expected === 'boolean') return '';
      if (value === undefined || (value === null && expected !== null)) return String(value);
      if (value === null || expected === null) return '';
      if (typeof expected === 'number') {
        if (typeof value !== 'number') return 'other';
        return Number.isFinite(value) || !Number.isFinite(expected) ? '' : String(value);
      }
      if (Array.isArray(expected)) {
        if (!Array.isArray(value)) return 'other';
        if (typeof expected[0] === 'number' && value.length < expected.length) return 'short';
        for (let i = 0; i < value.length; i++) {
          const why = __broken(value[i], i in expected ? expected[i] : expected[0]);
          if (why) return why;
        }
        return '';
      }
      for (const key of Object.keys(expected)) {
        const why = __broken(value[key], expected[key]);
        if (why) return why;
      }
      return '';
    }
    function __named(index, name, piece) {
      return (...args) => {
        const outer = __running;
        __running = index;
        const value = piece(...args);
        __running = outer;
        if (__checking && !__suspect) {
          const why = __broken(value, __pure(name, args));
          if (why) __suspect = { index, name, value: why };
        }
        return value;
      };
    }
    """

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
                \(name) = __named(\(index), \(PieceRunner.jsString(name)), \(value));
                """
            }
            timer.arm(seconds: PieceRunner.testTimeLimit)
            defer { timer.disarm() }
            context.evaluateScript(([wrapper] + swaps).joined(separator: "\n"), withSourceURL: URL(string: "user/\(piece.file.name).ts"))
            if timer.fired {
                throw EngineFailure.message(language.t("Time limit loading ", "Tempo esgotado ao carregar ") + piece.label)
            }
            if let error = context.exception {
                let failure = PieceRunner.compileError(error, file: piece.file.name, language: language)
                throw EngineFailure.message(language.t("The piece \(piece.label) did not load: ", "A peça \(piece.label) não carregou: ") + failure.message)
            }
        }
    }
}

private extension MinePiece {
    /// O nome da peça como a tela a chama.
    var label: String { title ?? file.name }
}
