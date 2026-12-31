import Foundation
import CodeCore
import LearnCore

/// The Rust installed on the machine: where `rustc` is and which version it reports.
///
/// An app opened from Finder does not inherit the terminal's PATH, so `rustc` is searched for where
/// rustup and Homebrew put it.
public struct RustToolchain: CodeToolchain, Equatable {
    public let rustc: URL
    /// `cargo` in the same folder as `rustc`, when available.
    public let cargo: URL?
    /// `rustfmt` in the same folder as `rustc`, when available.
    public let rustfmt: URL?
    /// `cargo-clippy` in the same folder as `rustc`, when available.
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

    /// The edition used for everything the app compiles.
    public static let edition = "2024"

    /// "1.100.1"
    public var shortVersion: String {
        version.split(separator: " ").dropFirst().first.map(String.init) ?? version
    }

    public static let installCommand = "curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh"

    /// The places to look, in order.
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

    /// The first `rustc` that answers `--version`. The rustup proxy with no default toolchain
    /// exists but fails, and is skipped.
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

    /// The environment of the compiler processes: the rustc folder ahead of the system PATH, so
    /// that the rustup proxy finds itself and the linker's `cc` is at hand.
    public static func environment(for rustc: URL) -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        let system = "/usr/bin:/bin:/usr/sbin:/sbin"
        env["PATH"] = rustc.deletingLastPathComponent().path + ":" + system
        env["RUST_BACKTRACE"] = "0"
        // Compiler messages come without color or terminal width.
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
