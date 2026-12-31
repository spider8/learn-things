import Foundation
import JavaScriptCore
import LearnCore
import PieceCore

/// Draws the course scenes on JavaScriptCore: the reference pieces, the learner's in place of the
/// ones they've done, and `draw` on top. The context and cache live only on the PieceRunner's
/// serial queue.
package final class ProjectionEngine: @unchecked Sendable {
    package let pieces: PieceRunner
    private let scripts: [PieceScript]
    private var cached: (files: [MinePiece], context: JSContext)?

    package init(sources: ProjectionSources) {
        scripts = sources.scripts + sources.scene
        pieces = PieceRunner(sucrase: sources.sucrase, references: sources.scripts, harness: sources.harness)
    }

    /// A scene's frame. `dark` picks the palette: the screen follows the system appearance, and the
    /// exported SVG always uses the light one.
    package func frame(_ scene: LabScene, mine: [MinePiece], language: AppLanguage, dark: Bool = false) async throws -> Drawing {
        try await pieces.perform { () -> Result<Drawing, Error> in
            Result { try self.render(scene, mine, language, dark) }
        }.get()
    }

    /// The value of an expression in the scene context, as JSON. This is how the tests check the
    /// calculations that aren't the learner's pieces, like the transition from the map to the
    /// globe.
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

    /// The context with the reference pieces, the learner's on top and the scene. It's kept while
    /// the learner's pieces stay the same.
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
        // A piece that throws in the middle of the drawing comes back as text, so the screen can
        // say what the error was.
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
        // The one that throws may just be the one that got the bad value from another piece: the
        // second pass checks what each one returns, and the first to return something unusable is
        // the culprit.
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

    /// The name of the learner's piece that was running when the drawing stopped.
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

    /// The first piece that returned something the drawing can't use, where the reference one
    /// returns a good value.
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

    /// Each of the learner's functions marks its piece while running, and the mark stays where it
    /// was if it throws or doesn't finish. With `__checking`, what it returns is compared, by type
    /// only, with what the reference returns for the same input, with the reference pieces all in
    /// place.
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

    // Only the functions the checkpoint declares get in. A file without one of them can't get
    // credit for the reference implementation.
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
    /// The piece's name as the screen calls it.
    var label: String { title ?? file.name }
}
