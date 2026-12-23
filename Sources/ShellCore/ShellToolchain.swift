import Foundation
import CodeCore
import LearnCore

/// O shell que roda tudo no app, e o ShellCheck, se estiver instalado.
///
/// O curso usa sempre o `/bin/bash` que vem com o macOS (o 3.2, o último sob a GPLv2): existe em
/// todo Mac, então nada precisa ser instalado, e as saídas dos exercícios são as mesmas em
/// qualquer máquina. As ferramentas de texto também são as do sistema (`/usr/bin`), as versões
/// BSD de `grep`, `sed`, `awk` e companhia.
public struct ShellToolchain: CodeToolchain, Equatable {
    public static let bash = "/bin/bash"

    /// "3.2.57(1)-release"
    public let bashVersion: String
    /// O `shellcheck` encontrado, que o Rascunho usa para apontar defeitos prováveis.
    public let shellcheck: URL?
    /// "0.12.0"
    public let shellcheckVersion: String?

    public init(bashVersion: String, shellcheck: URL?, shellcheckVersion: String?) {
        self.bashVersion = bashVersion
        self.shellcheck = shellcheck
        self.shellcheckVersion = shellcheckVersion
    }

    /// "3.2.57"
    public var shortVersion: String {
        String(bashVersion.prefix { $0.isNumber || $0 == "." })
    }

    public static let shellcheckInstallCommand = "brew install shellcheck"

    /// Um app aberto pelo Finder não herda o PATH do terminal: o ShellCheck é procurado onde o
    /// Homebrew e o MacPorts o põem.
    public static let shellcheckCandidates = ["/opt/homebrew/bin/shellcheck", "/usr/local/bin/shellcheck", "/opt/local/bin/shellcheck"]

    public static func detect() async -> ShellToolchain {
        let env = environment(home: FileManager.default.temporaryDirectory)
        let version = (try? await ProcessRunner.run(bash, arguments: ["-c", "printf %s \"$BASH_VERSION\""], environment: env,
                                                    timeout: .seconds(5)))?.stdout ?? ""
        var checker: URL?
        var checkerVersion: String?
        for path in shellcheckCandidates where FileManager.default.isExecutableFile(atPath: path) {
            let result = try? await ProcessRunner.run(path, arguments: ["--version"], environment: env, timeout: .seconds(10))
            guard let result, result.succeeded else { continue }
            checker = URL(fileURLWithPath: path)
            checkerVersion = result.stdout.split(separator: "\n").first { $0.hasPrefix("version:") }
                .map { $0.dropFirst("version:".count).trimmingCharacters(in: .whitespaces) }
            break
        }
        return ShellToolchain(bashVersion: version.isEmpty ? "3.2" : version, shellcheck: checker, shellcheckVersion: checkerVersion)
    }

    /// O ambiente de todo script do app, montado do zero e não herdado: o PATH do sistema (as
    /// ferramentas BSD de `/usr/bin`), a pasta da rodada como `HOME` e `TMPDIR` (um `rm -rf ~/x`
    /// fica lá dentro), e UTF-8 em inglês, para as mensagens baterem com as do glossário e a
    /// ordem do `sort` ser a mesma em toda máquina. Com `builtinsOnly`, o PATH não tem programa
    /// nenhum, e só o que é do próprio bash funciona.
    public static func environment(home: URL, builtinsOnly: Bool = false) -> [String: String] {
        let user = NSUserName()
        return [
            "PATH": builtinsOnly ? "/var/empty" : "/usr/bin:/bin:/usr/sbin:/sbin",
            "HOME": home.path,
            "TMPDIR": home.path + "/",
            "PWD": home.path,
            "LANG": "en_US.UTF-8",
            "TERM": "dumb",
            "USER": user,
            "LOGNAME": user,
            "SHELL": bash,
            "PS4": "+ ",
        ]
    }

    public var version: String { "GNU bash \(bashVersion)" }
    public func summary(in language: AppLanguage) -> String { "bash \(shortVersion)" }
    public var title: String { "bash \(shortVersion)" }
    public var location: String { Self.bash }

    public func note(in language: AppLanguage) -> String {
        language.t("The bash that comes with macOS: nothing to install. The text tools are the BSD ones in /usr/bin.",
                   "O bash que vem com o macOS: nada para instalar. As ferramentas de texto são as BSD de /usr/bin.")
    }

    public func runner(language: AppLanguage) -> any CodeRunner { ShellRunner(language: language, shellcheck: shellcheck) }

    /// O mesmo bash, sem o ShellCheck: `-shellcheck missing` mostra o Rascunho como fica sem ele.
    public var withoutShellCheck: ShellToolchain {
        ShellToolchain(bashVersion: bashVersion, shellcheck: nil, shellcheckVersion: nil)
    }
}
