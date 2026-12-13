import Foundation
import CodeCore
import LearnCore

/// O shell que roda tudo no app, e o ShellCheck, se estiver instalado.
///
/// O curso usa sempre o `/bin/bash` que vem com o macOS (o 3.2, o último sob a GPLv2): existe em
/// todo Mac, então nada precisa ser instalado, e as saídas dos exercícios são as mesmas em
/// qualquer máquina. As ferramentas de texto também são as do sistema (`/usr/bin`), as versões
/// BSD de `grep`, `sed`, `awk` e companhia.
public struct ShellInfo: Sendable, Equatable {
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

    public static func detect() async -> ShellInfo {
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
        return ShellInfo(bashVersion: version.isEmpty ? "3.2" : version, shellcheck: checker, shellcheckVersion: checkerVersion)
    }

    /// O ambiente de todo script do app, montado do zero e não herdado: o PATH do sistema (as
    /// ferramentas BSD de `/usr/bin`), a pasta da rodada como `HOME` e `TMPDIR` (um `rm -rf ~/x`
    /// fica lá dentro), e UTF-8 em inglês, para as mensagens baterem com as do glossário e a
    /// ordem do `sort` ser a mesma em toda máquina.
    public static func environment(home: URL) -> [String: String] {
        let user = NSUserName()
        return [
            "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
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
}

/// Palavras de uma linha de argumentos, como o shell as separaria: espaços separam, aspas
/// simples e duplas juntam, `\` escapa o caractere seguinte. Sem expansões.
public enum ShellWords {
    public static func split(_ text: String) -> [String] {
        var words: [String] = []
        var current = ""
        var inWord = false
        var quote: Character?
        var escaped = false
        for c in text {
            if escaped {
                current.append(c)
                escaped = false
                continue
            }
            if c == "\\", quote != "'" {
                escaped = true
                inWord = true
                continue
            }
            if let q = quote {
                if c == q { quote = nil } else { current.append(c) }
                continue
            }
            if c == "'" || c == "\"" {
                quote = c
                inWord = true
            } else if c == " " || c == "\t" || c == "\n" {
                if inWord { words.append(current) }
                current = ""
                inWord = false
            } else {
                current.append(c)
                inWord = true
            }
        }
        if inWord { words.append(current) }
        return words
    }
}
