import Foundation

/// What the command line asks of this run, read once by the app at launch and handed to each course
/// in `CourseEntry.open`. It serves to check screens without clicking:
/// `-route sql/exercise:estoque-baixo -test solution -lang pt -window 1160x680`.
/// Saved settings (`-showInspector NO`) don't go through here: `@AppStorage` already reads them
/// from the command line.
public struct LaunchOptions: Sendable, Equatable {
    /// `-route rust/chapter:ownership` opens a course on a screen; `-route library`, the Welcome screen.
    public var route: String?
    /// `-lang en|pt`, in this run only: the saved choice stays as is.
    public var language: AppLanguage?
    /// `-appearance light`, `dark`, `light-hc` or `dark-hc`.
    public var appearance: String?
    /// `-window 1160x680`.
    public var windowSize: CGSize?
    /// `-test starter`, `solution`, `<arquivo>` or `<n>`: the screen opened by `-route` already
    /// appears in use. With it, the course saves progress separately. In the pocket browser,
    /// `mistake` turns on the solutions with a known defect, to see the WebKit differences over the
    /// page.
    public var test: String?
    /// `-anchor <seção>`: the chapter opened by `-route` already scrolled to there.
    public var anchor: String?
    /// `-scenario roteamento`: the scenario of the TCP networking lab or HTTP client, or of the SQL
    /// concurrency lab. In Build a database, `demo` or `wal` in the pocket database, the Power
    /// failure script (`inserts:off` without a log), the challenge on display or the Two processes
    /// script (`readers`, `writers`, `restart`).
    public var scenario: String?
    /// `-step 40`: the step of the TCP networking lab, counted from 1; in Power failure, how many
    /// operations happen before the cut; in Two processes, how many steps have already run on open.
    public var step: Int?
    /// `-view tree`: the view or tab of the screen opened by `-route`. In the pocket database,
    /// `tree`, `wal` or `sqlite` (the file already checked with sqlite3); in Power failure, `all`
    /// (every cut), `sqlite`, `lost` or `torn`; in the Challenges, `all` (all run); in the pocket
    /// browser, the inspector tab (`style` selects the page's first `h1`); in a Shell chapter,
    /// `stages` opens the chapter's longest pipeline in Stages, scrolled to its section.
    public var view: String?
    /// `-toolchain missing` pretends the course's tool doesn't exist; in Go, `old` makes it too
    /// old.
    public var toolchain: String?
    /// `-shellcheck missing`: Shell as it looks without ShellCheck.
    public var shellcheck: String?
    /// `-search "skip locked"`: the window opens with the global search panel and that text.
    public var search: String?
    /// `-explain fake`, `off`, `not-ready`, `language`, `ineligible` or `error`: Explain answers
    /// with a fake model, to see each state without Apple Intelligence.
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
        // As the TCP lab has always read it: a `-step` that isn't a number is 0.
        step = defaults.object(forKey: "step") != nil ? defaults.integer(forKey: "step") : nil
        view = defaults.string(forKey: "view")
        toolchain = defaults.string(forKey: "toolchain")
        shellcheck = defaults.string(forKey: "shellcheck")
        search = defaults.string(forKey: "search")
        explain = defaults.string(forKey: "explain")
    }
}
