import Foundation

/// O que a linha de comando pede a esta execução, lido uma vez pelo app na abertura e entregue a
/// cada curso em `CourseEntry.open`. Serve para conferir telas sem clicar:
/// `-route sql/exercise:estoque-baixo -test solution -lang pt -window 1160x680`.
/// Os ajustes gravados (`-showInspector NO`) não passam por aqui: o `@AppStorage` já os lê da
/// linha de comando.
public struct LaunchOptions: Sendable, Equatable {
    /// `-route rust/chapter:ownership` abre um curso numa tela; `-route library`, as Boas-vindas.
    public var route: String?
    /// `-lang en|pt`, só nesta execução: a escolha gravada fica como está.
    public var language: AppLanguage?
    /// `-appearance light`, `dark`, `light-hc` ou `dark-hc`.
    public var appearance: String?
    /// `-window 1160x680`.
    public var windowSize: CGSize?
    /// `-test starter`, `solution`, `<arquivo>` ou `<n>`: a tela aberta por `-route` já aparece
    /// em uso. Com ele, o curso grava o progresso à parte. No navegador de bolso, `mistake` liga
    /// as soluções com um defeito conhecido, para ver as diferenças do WebKit sobre a página.
    public var test: String?
    /// `-anchor <seção>`: o capítulo aberto por `-route` já rolado até ali.
    public var anchor: String?
    /// `-scenario roteamento`: o cenário do laboratório de rede ou do cliente HTTP do
    /// TCP, ou o do laboratório de concorrência do SQL. No Banco de dados, `demo` ou `wal` no
    /// banco de bolso, o roteiro da Queda de energia (`inserts:off` sem log), o desafio à mostra ou
    /// o roteiro de Dois processos (`readers`, `writers`, `restart`).
    public var scenario: String?
    /// `-step 40`: o passo do laboratório de rede do TCP, contado a partir de 1; na Queda de
    /// energia, quantas operações acontecem antes do corte; em Dois processos, quantos passos já
    /// rodaram ao abrir.
    public var step: Int?
    /// `-view tree`: a vista ou a aba da tela aberta por `-route`. No banco de bolso, `tree`,
    /// `wal` ou `sqlite` (o arquivo já conferido com o sqlite3); na Queda de energia, `all` (todo
    /// corte), `sqlite`, `lost` ou `torn`; nos Desafios, `all` (todos rodados); no navegador de
    /// bolso, a aba do inspetor (`style` seleciona o primeiro `h1` da página); num capítulo do Shell, `stages` abre em
    /// Etapas o pipeline mais longo do capítulo, rolado até a seção dele.
    public var view: String?
    /// `-toolchain missing` finge que a ferramenta do curso não existe; no Go, `old` a faz velha
    /// demais.
    public var toolchain: String?
    /// `-shellcheck missing`: o Shell como fica sem o ShellCheck.
    public var shellcheck: String?
    /// `-search "skip locked"`: a janela já abre com o painel da busca global e esse texto.
    public var search: String?
    /// `-explain fake`, `off`, `not-ready`, `language`, `ineligible` ou `error`: o Explicar
    /// responde com um modelo falso, para ver cada estado sem o Apple Intelligence.
    public var explain: String?

    public init(defaults: UserDefaults) {
        route = defaults.string(forKey: "route")
        language = defaults.string(forKey: "lang").flatMap { AppLanguage(rawValue: $0.lowercased()) }
        appearance = defaults.string(forKey: "appearance")
        let size = (defaults.string(forKey: "window") ?? "").split(separator: "x").compactMap { Double($0) }
        windowSize = size.count == 2 ? CGSize(width: size[0], height: size[1]) : nil
        test = defaults.string(forKey: "test")
        anchor = defaults.string(forKey: "anchor")
        scenario = defaults.string(forKey: "scenario")
        // Como o laboratório do TCP sempre leu: um `-step` que não é número vale 0.
        step = defaults.object(forKey: "step") != nil ? defaults.integer(forKey: "step") : nil
        view = defaults.string(forKey: "view")
        toolchain = defaults.string(forKey: "toolchain")
        shellcheck = defaults.string(forKey: "shellcheck")
        search = defaults.string(forKey: "search")
        explain = defaults.string(forKey: "explain")
    }
}
