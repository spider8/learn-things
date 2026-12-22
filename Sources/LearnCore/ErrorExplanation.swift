import Foundation

/// O que deu errado num exercício, do jeito que o modelo do Mac recebe para explicar: o curso, o
/// enunciado, o código do aluno e a falha. Cada curso converte o resultado dele neste formato.
/// A solução e as dicas nunca entram (docs/explique-meu-erro.md).
public struct ErrorReport: Sendable, Hashable {
    public var course: CourseID
    public var exercise: String
    /// O enunciado em Markdown; o pedido o leva sem a marcação.
    public var statement: String
    public var fileName: String?
    public var code: String
    public var failure: Failure

    public init(course: CourseID, exercise: String, statement: String, fileName: String? = nil, code: String, failure: Failure) {
        self.course = course
        self.exercise = exercise
        self.statement = statement
        self.fileName = fileName
        self.code = code
        self.failure = failure
    }

    public enum Failure: Sendable, Hashable {
        /// Não compilou, ou a sintaxe foi recusada: os erros, na ordem em que a ferramenta os deu.
        case compile([Problem])
        case test(FailedTest)
    }

    /// Um erro do compilador, da leitura da sintaxe ou do banco.
    public struct Problem: Sendable, Hashable {
        public var code: String?
        public var message: String
        public var line: Int?
        /// O trecho como o terminal mostraria, com a marca na coluna.
        public var rendered: String?

        public init(code: String? = nil, message: String, line: Int? = nil, rendered: String? = nil) {
            self.code = code
            self.message = message
            self.line = line
            self.rendered = rendered
        }
    }

    public struct FailedTest: Sendable, Hashable {
        public var name: String
        /// O que o teste chama: `fn dobro`, `$ bash conta.sh -v`.
        public var call: String?
        /// O que o painel mostra do teste, já com o rótulo no idioma do app.
        public var facts: [Fact]
        /// A linha do código do aluno onde quebrou, quando se sabe.
        public var line: Int?
        public var timedOut: Bool

        public init(name: String, call: String? = nil, facts: [Fact], line: Int? = nil, timedOut: Bool = false) {
            self.name = name
            self.call = call
            self.facts = facts
            self.line = line
            self.timedOut = timedOut
        }
    }

    public struct Fact: Sendable, Hashable {
        public var label: String
        public var text: String

        public init(_ label: String, _ text: String) {
            self.label = label
            self.text = text
        }
    }

    /// A linha em volta da qual o código é mostrado quando é longo demais.
    var focusLine: Int? {
        switch failure {
        case .compile(let problems): problems.lazy.compactMap(\.line).first
        case .test(let test): test.line
        }
    }
}

/// As instruções e o pedido mandados ao modelo do Mac. Funções puras, para os testes alcançarem
/// sem o modelo.
public enum ExplainPrompt {
    /// O modelo do Mac tem 4.096 tokens de contexto, entrada e saída juntas. Estes limites deixam
    /// o pedido em cerca de 6.000 caracteres (uns 2.000 tokens).
    static let totalLimit = 6_000
    static let statementLimit = 800
    static let fullCodeLines = 120
    static let windowLines = 40
    static let minimumWindow = 8
    static let problemLimit = 3
    static let renderedLimit = 1_500
    static let factLimit = 600

    /// O nome da linguagem em que o aluno escreveu, como o modelo a conhece.
    static func languageName(_ course: CourseID, in lang: AppLanguage) -> String {
        switch course {
        case .rust: "Rust"
        case .go: "Go"
        case .shell: lang.t("shell scripting (bash)", "shell script (bash)")
        case .sql: "SQL (PostgreSQL)"
        case .tcp, .parsers, .database, .editor, .browser, .projection: "TypeScript"
        }
    }

    public static func instructions(for course: CourseID, in lang: AppLanguage) -> String {
        let name = languageName(course, in: lang)
        return lang.t(
            """
            You are a patient tutor in a beginners' \(name) course. A student ran the code of an exercise and got an error. \
            Explain in English, in plain language, what the error means and its likely cause in the student's code, citing the line. \
            Say what to look at or change, but do not write the whole solution: at most one line of example code. \
            The goal is for the student to fix it on their own. \
            Answer in at most 150 words, in simple Markdown: short paragraphs, inline code between backticks, and at most one list. \
            If you are not sure of the cause, say so instead of making one up.
            """,
            """
            Você é um tutor paciente de um curso de \(name) para iniciantes. Um aluno rodou o código de um exercício e recebeu um erro. \
            Explique em português do Brasil, em linguagem simples, o que o erro quer dizer e qual é a causa provável no código do aluno, citando a linha. \
            Diga o que olhar ou mudar, mas não escreva a solução inteira: no máximo uma linha de código de exemplo. \
            O objetivo é o aluno consertar sozinho. \
            Responda em até 150 palavras, em Markdown simples: parágrafos curtos, código em linha entre crases e no máximo uma lista. \
            Se não tiver certeza da causa, diga isso em vez de inventar.
            """)
    }

    public static func prompt(for report: ErrorReport, in lang: AppLanguage) -> String {
        let t = lang.t
        var head = "## " + t("Exercise: ", "Exercício: ") + report.exercise + "\n"
        let statement = clip(plain(report.statement), statementLimit)
        if !statement.isEmpty { head += statement + "\n" }

        var tail: String
        switch report.failure {
        case .compile(let problems):
            tail = "## " + compileHeading(report.course, in: lang) + "\n"
            var budget = renderedLimit
            for problem in problems.prefix(problemLimit) {
                var line = "- "
                if let number = problem.line { line += t("Line \(number)", "Linha \(number)") + ", " }
                if let code = problem.code { line += code + ": " }
                tail += line + problem.message + "\n"
                if let rendered = problem.rendered, rendered != problem.message, budget > 0 {
                    let shown = clip(rendered, budget)
                    budget -= shown.count
                    tail += fence(shown)
                }
            }
            if problems.count > problemLimit {
                tail += t("(\(problems.count - problemLimit) more errors not shown)", "(mais \(problems.count - problemLimit) erros, não mostrados)") + "\n"
            }
        case .test(let test):
            tail = "## " + (test.timedOut ? t("Test that timed out: ", "Teste que passou do tempo: ") : t("Failing test: ", "Teste que falhou: ")) + test.name + "\n"
            if let call = test.call { tail += t("It runs: ", "Ele roda: ") + "`\(call)`\n" }
            if let line = test.line { tail += t("It broke at line \(line) of the student's code.", "Quebrou na linha \(line) do código do aluno.") + "\n" }
            for fact in test.facts {
                tail += "\(fact.label):\n" + fence(clip(fact.text, factLimit))
            }
        }

        let codeTitle = "## " + t("Student's code", "Código do aluno") + (report.fileName.map { " (\($0))" } ?? "") + "\n"
        let budget = max(1_200, totalLimit - head.count - tail.count - codeTitle.count - 10)
        return head + "\n" + codeTitle + fence(numbered(report.code, focus: report.focusLine, budget: budget)) + "\n" + tail
    }

    /// O código com número de linha. Inteiro até `fullCodeLines` linhas e `budget` caracteres;
    /// além disso, uma janela em volta da linha do erro (ou o começo, sem linha), com `…` nos
    /// cortes, encolhendo até caber.
    static func numbered(_ code: String, focus: Int?, budget: Int) -> String {
        var lines = code.components(separatedBy: "\n")
        if lines.count > 1, lines.last == "" { lines.removeLast() }
        let width = String(lines.count).count
        func render(_ range: ClosedRange<Int>) -> String {
            var out: [String] = []
            if range.lowerBound > 1 { out.append("…") }
            for n in range {
                let number = String(n)
                out.append(String(repeating: " ", count: width - number.count) + number + " │ " + lines[n - 1])
            }
            if range.upperBound < lines.count { out.append("…") }
            return out.joined(separator: "\n")
        }
        guard !lines.isEmpty else { return "" }
        let whole = render(1...lines.count)
        if lines.count <= fullCodeLines, whole.count <= budget { return whole }

        let center = min(max(focus ?? 1, 1), lines.count)
        var size = min(windowLines, lines.count)
        while true {
            var start = focus == nil ? 1 : max(1, center - size / 2)
            let end = min(lines.count, start + size - 1)
            start = max(1, end - size + 1)
            let shown = render(start...end)
            if shown.count <= budget || size <= minimumWindow { return clip(shown, budget) }
            size -= 4
        }
    }

    /// Como cada linguagem diz que recusou o código antes de qualquer teste.
    static func compileHeading(_ course: CourseID, in lang: AppLanguage) -> String {
        switch course {
        case .sql: lang.t("PostgreSQL raised an error running the code", "O PostgreSQL deu erro ao rodar o código")
        case .shell: lang.t("bash rejected the script before running it", "O bash recusou o script antes de rodar")
        default: lang.t("The code does not compile", "O código não compila")
        }
    }

    /// O texto do Markdown (ou do HTML dos guias) sem a marcação que não ajuda o modelo: tags,
    /// títulos, negrito, links e imagens. As crases ficam: dizem o que é código.
    static func plain(_ markdown: String) -> String {
        var text = markdown
        // Antes das outras tags: sem isso `10<sup>18</sup>` vira 1018.
        for (tag, script) in [("sup", RichScript.sup), ("sub", .sub)] {
            while let match = text.range(of: "<\(tag)>[^<]*</\(tag)>", options: [.regularExpression, .caseInsensitive]) {
                let inner = text[match].dropFirst(tag.count + 2).dropLast(tag.count + 3)
                text.replaceSubrange(match, with: script.plain(RichText.decodeEntities(String(inner)))
                    .replacingOccurrences(of: "<", with: "&lt;"))
            }
        }
        text = text.replacingOccurrences(of: #"<code>([^<]*)</code>"#, with: "`$1`", options: .regularExpression)
        text = text.replacingOccurrences(of: #"</?(p|br|li|ul|ol|div|pre|h[1-6])\b[^>]*>"#, with: "\n", options: [.regularExpression, .caseInsensitive])
        // Só as tags de HTML: `Vec<String>` num enunciado de Rust é código, e fica.
        text = text.replacingOccurrences(of: #"</?(code|em|strong|b|i|a|span|kbd|sup|sub|small|blockquote|table|thead|tbody|tr|td|th)\b[^>]*>"#,
                                         with: "", options: [.regularExpression, .caseInsensitive])
        for (entity, char) in [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&nbsp;", " "), ("&amp;", "&")] {
            text = text.replacingOccurrences(of: entity, with: char)
        }
        text = text.replacingOccurrences(of: #"!\[[^\]]*\]\([^)]*\)"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\[([^\]]+)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
        text = text.replacingOccurrences(of: #"(?m)^#{1,6}\s*"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "")
        text = text.replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func clip(_ text: String, _ limit: Int) -> String {
        text.count <= limit ? text : String(text.prefix(max(0, limit - 1))) + "…"
    }

    private static func fence(_ text: String) -> String {
        "```\n" + text + "\n```\n"
    }
}

/// Se o modelo do Mac pode explicar agora.
public enum ExplainAvailability: Sendable, Equatable {
    case available
    /// Este Mac nunca vai ter o modelo (Mac Intel, máquina virtual): o botão nem aparece.
    case ineligible
    case unavailable(ExplainProblem)
}

/// Por que não veio uma explicação. Guardado como dado, e o texto é escolhido ao desenhar: trocar
/// o idioma com o cartão aberto troca a mensagem.
public enum ExplainProblem: Sendable, Hashable, CaseIterable {
    case appleIntelligenceOff
    case notReady
    case language
    case tooLong
    case refused
    case busy
    case failed

    public func message(_ lang: AppLanguage) -> String {
        switch self {
        case .appleIntelligenceOff:
            lang.t("Apple Intelligence is turned off. Turn it on in System Settings › Apple Intelligence & Siri so the Mac's model can explain errors.",
                   "O Apple Intelligence está desligado. Ligue em Ajustes do Sistema › Apple Intelligence e Siri para o modelo do Mac explicar erros.")
        case .notReady:
            lang.t("The Mac's model is still downloading or getting ready. Try again in a few minutes.",
                   "O modelo do Mac ainda está sendo baixado ou preparado. Tente de novo em alguns minutos.")
        case .language:
            lang.t("The Mac's model doesn't answer in English on this Mac.",
                   "O modelo do Mac não responde em português neste Mac. Troque o idioma do app para inglês para ver a explicação.")
        case .tooLong:
            lang.t("The error and the code are too long for the Mac's model. Try with one error at a time.",
                   "O erro e o código são longos demais para o modelo do Mac. Tente com um erro de cada vez.")
        case .refused:
            lang.t("The Mac's model wouldn't answer about this code.",
                   "O modelo do Mac não quis responder sobre este código.")
        case .busy:
            lang.t("The Mac's model is busy. Try again in a moment.",
                   "O modelo do Mac está ocupado. Tente de novo em instantes.")
        case .failed:
            lang.t("The Mac's model couldn't answer right now.",
                   "O modelo do Mac não conseguiu responder agora.")
        }
    }

    public var canRetry: Bool {
        switch self {
        case .language, .refused: false
        default: true
        }
    }

    /// Ligar o Apple Intelligence é com os Ajustes do Sistema.
    public var opensSettings: Bool { self == .appleIntelligenceOff }
}
