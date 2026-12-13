import Foundation
import LearnCore

/// Um bloco de código de um capítulo. A linha de abertura diz o que fazer com ele (rodar, mostrar
/// o erro de compilação, só mostrar), e algumas linhas rodam sem aparecer. Cada linguagem monta o
/// seu a partir da abertura e do corpo (`CodeLanguage.example`).
public struct CodeExample: Sendable, Hashable {
    public enum Mode: Sendable, Hashable {
        /// Roda.
        case run
        /// Compila, mas o erro de compilação é o ponto do exemplo.
        case compileFail
        /// Só para ler: pedaço solto, saída de terminal, pseudocódigo.
        case display
    }

    public let mode: Mode
    /// A abertura inteira, como está no Markdown: `rust,compile_fail,E0382`.
    public let info: String
    /// A linguagem da abertura: `rust`, `go`, `bash`, `text`.
    public let language: String
    /// O que aparece na página.
    public let display: String
    /// O que vai para o compilador ou para o bash, com as linhas escondidas e o que a linguagem
    /// acrescenta (um `fn main`, o `package main`).
    public let source: String
    /// O programa para abrir no Rascunho.
    public let editable: String
    /// Termina em pânico de propósito (`should_panic`).
    public let panics: Bool
    /// Existe para mostrar um aviso (`aviso`).
    public let warns: Bool
    /// Termina com código diferente de 0 de propósito (`falha`).
    public let fails: Bool
    /// O primeiro erro que o exemplo precisa dar, quando a abertura o diz: um código
    /// (`E0382`) ou um trecho da mensagem (`erro:declared and not used`).
    public let expectedError: String?
    /// Quando o último comando é um pipeline: as etapas, para ver uma por uma.
    public let pipeline: PipelineTrace?
    /// O que o app pôs antes do código na primeira linha de `source`.
    public let header: String
    /// Para cada linha de `source`, a linha de `display` de onde ela veio (contando do zero), ou
    /// nil para as que o app escreveu e as escondidas. Vazio quando as linhas batem uma a uma.
    public let shownLine: [Int?]

    public init(mode: Mode, info: String, language: String, display: String, source: String, editable: String? = nil,
                panics: Bool = false, warns: Bool = false, fails: Bool = false, expectedError: String? = nil,
                pipeline: PipelineTrace? = nil, header: String = "", shownLine: [Int?] = []) {
        self.mode = mode
        self.info = info
        self.language = language
        self.display = display
        self.source = source
        self.editable = editable ?? source
        self.panics = panics
        self.warns = warns
        self.fails = fails
        self.expectedError = expectedError
        self.pipeline = pipeline
        self.header = header
        self.shownLine = shownLine
    }

    /// Um bloco que só aparece: o texto é o mesmo na página e no que rodaria.
    public static func displayOnly(info: String, language: String, body: String) -> CodeExample {
        CodeExample(mode: .display, info: info, language: language, display: body, source: body)
    }

    public var runnable: Bool { mode != .display }

    /// As palavras da abertura, sem espaços: `["rust", "compile_fail", "E0382"]`.
    public static func tags(_ info: String) -> [String] {
        info.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    /// Para cada linha do corpo, a posição dela entre as que aparecem, ou nil se ela é escondida.
    public static func visibleLines(_ lines: [String], hidden: (String) -> Bool) -> [Int?] {
        var shown: [Int?] = []
        var visible = 0
        for line in lines {
            shown.append(hidden(line) ? nil : visible)
            if !hidden(line) { visible += 1 }
        }
        return shown
    }
}

/// Uma explicação curta de um erro ou pânico conhecido, no idioma do app.
public struct GlossaryEntry: Sendable, Hashable, Identifiable {
    /// O código do erro (`E0382`) ou um nome que identifica a mensagem.
    public let id: String
    public let title: String
    /// Markdown curto: o que aconteceu e o conserto mais comum.
    public let text: String

    public init(id: String, title: String, text: String) {
        self.id = id
        self.title = title
        self.text = text
    }
}
