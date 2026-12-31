import Foundation
import CodeCore
import LearnCore

/// The Go installed on the machine: where the `go` command is and which version it says it is.
///
/// An app opened from the Finder doesn't inherit the terminal's PATH, so `go` is looked for in the
/// places where the official installer, Homebrew and `golang.org/dl` put it.
public struct GoToolchain: CodeToolchain, Equatable {
    public let go: URL
    /// "go version go1.27.5 darwin/arm64"
    public let version: String

    public init(go: URL, version: String) {
        self.go = go
        self.version = version
    }

    /// The language version written in the `go.mod` of everything the app compiles. A Go older than
    /// it rejects the module, so it is also the minimum the app accepts.
    public static let languageVersion = "1.25"

    /// "1.27.5"
    public var shortVersion: String {
        version.split(separator: " ").first { $0.hasPrefix("go1") }.map { String($0.dropFirst(2)) } ?? version
    }

    /// Go is new enough for the app's `go.mod`.
    public var isSupported: Bool {
        Self.compare(shortVersion, Self.languageVersion) >= 0
    }

    public static let downloadPage = URL(string: "https://go.dev/dl/")!
    public static let installCommand = "brew install go"

    /// The places to look, in order.
    public static func candidates(home: URL = FileManager.default.homeDirectoryForCurrentUser,
                                  environment: [String: String] = ProcessInfo.processInfo.environment) -> [URL] {
        var dirs: [URL] = []
        if let root = environment["GOROOT"], !root.isEmpty {
            dirs.append(URL(fileURLWithPath: root).appendingPathComponent("bin"))
        }
        dirs.append(URL(fileURLWithPath: "/usr/local/go/bin"))
        dirs.append(URL(fileURLWithPath: "/opt/homebrew/bin"))
        dirs.append(URL(fileURLWithPath: "/usr/local/bin"))
        // `go install golang.org/dl/go1.x@latest` puts each version in ~/sdk/go1.x.
        let sdk = home.appendingPathComponent("sdk")
        let versions = ((try? FileManager.default.contentsOfDirectory(atPath: sdk.path)) ?? [])
            .filter { $0.hasPrefix("go1") }
            .sorted { compare(String($0.dropFirst(2)), String($1.dropFirst(2))) > 0 }
        dirs += versions.map { sdk.appendingPathComponent($0).appendingPathComponent("bin") }
        return dirs.map { $0.appendingPathComponent("go") }
    }

    /// The first `go` that answers `version`, preferably one the app accepts.
    public static func locate(candidates: [URL] = candidates()) async -> GoToolchain? {
        var tooOld: GoToolchain?
        for url in candidates where FileManager.default.isExecutableFile(atPath: url.path) {
            let result = try? await ProcessRunner.run(url, arguments: ["version"], environment: environment(for: url),
                                                      timeout: .seconds(20))
            guard let result, result.succeeded else { continue }
            let version = result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            guard version.hasPrefix("go version ") else { continue }
            let found = GoToolchain(go: url, version: version)
            if found.isSupported { return found }
            tooOld = tooOld ?? found
        }
        return tooOld
    }

    /// The environment of the `go` processes: its folder ahead of the system PATH, no downloading
    /// another version or modules (everything runs without internet) and no cgo, which would ask
    /// for a C compiler. On macOS `-race` works anyway: since Go 1.20 it doesn't use cgo.
    public static func environment(for go: URL) -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = go.deletingLastPathComponent().path + ":/usr/bin:/bin:/usr/sbin:/sbin"
        env["GOTOOLCHAIN"] = "local"
        env["GOPROXY"] = "off"
        env["GOFLAGS"] = ""
        env["GOWORK"] = "off"
        env["GO111MODULE"] = "on"
        env["CGO_ENABLED"] = "0"
        env["GOTRACEBACK"] = "single"
        env["TERM"] = "dumb"
        for key in ["GOOS", "GOARCH", "GOEXPERIMENT", "GODEBUG", "GOMAXPROCS"] { env.removeValue(forKey: key) }
        return env
    }

    public func environment() -> [String: String] { Self.environment(for: go) }

    /// Compares "1.27.5" with "1.25": negative, zero or positive.
    public static func compare(_ a: String, _ b: String) -> Int {
        func parts(_ s: String) -> [Int] {
            s.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 }
        }
        let x = parts(a), y = parts(b)
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
            if l != r { return l < r ? -1 : 1 }
        }
        return 0
    }

    public func summary(in language: AppLanguage) -> String { "Go \(shortVersion)" }
    public var title: String { "Go \(shortVersion)" }
    public var location: String { go.path }

    public func note(in language: AppLanguage) -> String {
        language.t("The course's modules declare go \(Self.languageVersion), with no cgo and no internet.",
                   "Os módulos do curso declaram go \(Self.languageVersion), sem cgo e sem internet.")
    }

    public func runner(language: AppLanguage) -> any CodeRunner { GoRunner(toolchain: self, language: language) }
}
