import Foundation
import CodeCore
import LearnCore

/// The shell that runs everything in the app, and ShellCheck, if installed.
///
/// The course always uses the `/bin/bash` that ships with macOS (3.2, the last under GPLv2): it
/// exists on every Mac, so nothing needs installing, and the exercise outputs are the same on any
/// machine. The text tools are the system's too (`/usr/bin`), the BSD versions of `grep`, `sed`,
/// `awk` and friends.
public struct ShellToolchain: CodeToolchain, Equatable {
    public static let bash = "/bin/bash"

    /// "3.2.57(1)-release"
    public let bashVersion: String
    /// The `shellcheck` found, which the Playground uses to point out likely defects.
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

    /// An app opened from Finder doesn't inherit the terminal's PATH: ShellCheck is looked for
    /// where Homebrew and MacPorts put it.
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

    /// The environment of every script in the app, built from scratch and not inherited: the system
    /// PATH (the BSD tools in `/usr/bin`), the run folder as `HOME` and `TMPDIR` (an `rm -rf ~/x`
    /// stays inside it), and UTF-8 in English, so messages match the glossary's and `sort` order is
    /// the same on every machine. With `builtinsOnly`, the PATH has no programs at all, and only
    /// what is part of bash itself works.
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

    /// The same bash, without ShellCheck: `-shellcheck missing` shows the Playground as it looks without it.
    public var withoutShellCheck: ShellToolchain {
        ShellToolchain(bashVersion: bashVersion, shellcheck: nil, shellcheckVersion: nil)
    }
}
