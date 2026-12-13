import Foundation
import CodeCore
import LearnCore

/// O Rust instalado na máquina: onde está o `rustc` e qual versão ele diz ser.
///
/// Um app aberto pelo Finder não herda o PATH do terminal, então o `rustc` é procurado nos
/// lugares em que o rustup e o Homebrew o põem.
public struct RustToolchain: CodeToolchain, Equatable {
    public let rustc: URL
    /// `cargo` na mesma pasta do `rustc`, quando disponível.
    public let cargo: URL?
    /// `rustfmt` na mesma pasta do `rustc`, quando disponível.
    public let rustfmt: URL?
    /// `cargo-clippy` na mesma pasta do `rustc`, quando disponível.
    public let hasClippy: Bool
    /// "rustc 1.100.1 (20ddd0171 2026-11-25)"
    public let version: String

    public init(rustc: URL, cargo: URL? = nil, rustfmt: URL? = nil, hasClippy: Bool? = nil, version: String) {
        self.rustc = rustc
        self.cargo = cargo ?? Self.toolBeside(rustc, named: "cargo")
        self.rustfmt = rustfmt ?? Self.toolBeside(rustc, named: "rustfmt")
        self.hasClippy = hasClippy ?? (Self.toolBeside(rustc, named: "cargo-clippy") != nil)
        self.version = version
    }

    public static func toolBeside(_ rustc: URL, named tool: String) -> URL? {
        let candidate = rustc.deletingLastPathComponent().appendingPathComponent(tool)
        return FileManager.default.isExecutableFile(atPath: candidate.path) ? candidate : nil
    }

    /// A edição usada em tudo o que o app compila.
    public static let edition = "2024"

    /// "1.100.1"
    public var shortVersion: String {
        version.split(separator: " ").dropFirst().first.map(String.init) ?? version
    }

    public static let installCommand = "curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh"

    /// Os lugares onde procurar, na ordem.
    public static func candidates(home: URL = FileManager.default.homeDirectoryForCurrentUser,
                                  environment: [String: String] = ProcessInfo.processInfo.environment) -> [URL] {
        var dirs: [URL] = []
        if let cargo = environment["CARGO_HOME"], !cargo.isEmpty {
            dirs.append(URL(fileURLWithPath: cargo).appendingPathComponent("bin"))
        }
        dirs.append(home.appendingPathComponent(".cargo/bin"))
        dirs.append(URL(fileURLWithPath: "/opt/homebrew/bin"))
        dirs.append(URL(fileURLWithPath: "/usr/local/bin"))
        return dirs.map { $0.appendingPathComponent("rustc") }
    }

    /// O primeiro `rustc` que responde a `--version`. O proxy do rustup sem toolchain padrão
    /// existe mas falha, e é pulado.
    public static func locate(candidates: [URL] = candidates()) async -> RustToolchain? {
        for url in candidates where FileManager.default.isExecutableFile(atPath: url.path) {
            let result = try? await ProcessRunner.run(url, arguments: ["--version"], environment: environment(for: url),
                                                      timeout: .seconds(20))
            if let result, result.succeeded {
                let version = result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
                if version.hasPrefix("rustc ") { return RustToolchain(rustc: url, version: version) }
            }
        }
        return nil
    }

    /// O ambiente dos processos do compilador: a pasta do rustc à frente do PATH do sistema, para
    /// o proxy do rustup se achar e o `cc` do linker estar à mão.
    public static func environment(for rustc: URL) -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        let system = "/usr/bin:/bin:/usr/sbin:/sbin"
        env["PATH"] = rustc.deletingLastPathComponent().path + ":" + system
        env["RUST_BACKTRACE"] = "0"
        // As mensagens do compilador não vêm coloridas nem com largura de terminal.
        env["TERM"] = "dumb"
        env.removeValue(forKey: "RUSTFLAGS")
        return env
    }

    public var environment: [String: String] { Self.environment(for: rustc) }

    public func summary(in language: AppLanguage) -> String {
        "rustc \(shortVersion) · " + language.t("edition", "edição") + " \(Self.edition)"
    }

    public var title: String { "rustc \(shortVersion)" }
    public var location: String { rustc.path }

    public func note(in language: AppLanguage) -> String {
        language.t("Edition \(Self.edition), in debug mode.", "Edição \(Self.edition), em modo de depuração.")
    }

    public func runner(language: AppLanguage) -> any CodeRunner { RustRunner(toolchain: self, language: language) }
}
