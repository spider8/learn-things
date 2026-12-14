import Foundation
import CodeCore
import LearnCore

/// O Go instalado na máquina: onde está o comando `go` e qual versão ele diz ser.
///
/// Um app aberto pelo Finder não herda o PATH do terminal, então o `go` é procurado nos lugares
/// em que o instalador oficial, o Homebrew e o `golang.org/dl` o põem.
public struct GoToolchain: CodeToolchain, Equatable {
    public let go: URL
    /// "go version go1.27.5 darwin/arm64"
    public let version: String

    public init(go: URL, version: String) {
        self.go = go
        self.version = version
    }

    /// A versão da linguagem gravada no `go.mod` de tudo o que o app compila. Um Go mais velho
    /// que ela recusa o módulo, então ela também é o mínimo que o app aceita.
    public static let languageVersion = "1.25"

    /// "1.27.5"
    public var shortVersion: String {
        version.split(separator: " ").first { $0.hasPrefix("go1") }.map { String($0.dropFirst(2)) } ?? version
    }

    /// O Go é novo o bastante para o `go.mod` do app.
    public var isSupported: Bool {
        Self.compare(shortVersion, Self.languageVersion) >= 0
    }

    public static let downloadPage = URL(string: "https://go.dev/dl/")!
    public static let installCommand = "brew install go"

    /// Os lugares onde procurar, na ordem.
    public static func candidates(home: URL = FileManager.default.homeDirectoryForCurrentUser,
                                  environment: [String: String] = ProcessInfo.processInfo.environment) -> [URL] {
        var dirs: [URL] = []
        if let root = environment["GOROOT"], !root.isEmpty {
            dirs.append(URL(fileURLWithPath: root).appendingPathComponent("bin"))
        }
        dirs.append(URL(fileURLWithPath: "/usr/local/go/bin"))
        dirs.append(URL(fileURLWithPath: "/opt/homebrew/bin"))
        dirs.append(URL(fileURLWithPath: "/usr/local/bin"))
        // `go install golang.org/dl/go1.x@latest` põe cada versão em ~/sdk/go1.x.
        let sdk = home.appendingPathComponent("sdk")
        let versions = ((try? FileManager.default.contentsOfDirectory(atPath: sdk.path)) ?? [])
            .filter { $0.hasPrefix("go1") }
            .sorted { compare(String($0.dropFirst(2)), String($1.dropFirst(2))) > 0 }
        dirs += versions.map { sdk.appendingPathComponent($0).appendingPathComponent("bin") }
        return dirs.map { $0.appendingPathComponent("go") }
    }

    /// O primeiro `go` que responde a `version`, de preferência um que o app aceite.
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

    /// O ambiente dos processos do `go`: a pasta dele à frente do PATH do sistema, nada de
    /// baixar outra versão nem módulos (tudo roda sem internet) e sem cgo, que pediria um
    /// compilador de C.
    public static func environment(for go: URL, race: Bool = false) -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = go.deletingLastPathComponent().path + ":/usr/bin:/bin:/usr/sbin:/sbin"
        env["GOTOOLCHAIN"] = "local"
        env["GOPROXY"] = "off"
        env["GOFLAGS"] = ""
        env["GOWORK"] = "off"
        env["GO111MODULE"] = "on"
        // O detector de corridas precisa de cgo e do clang das Command Line Tools.
        env["CGO_ENABLED"] = race ? "1" : "0"
        env["GOTRACEBACK"] = "single"
        env["TERM"] = "dumb"
        for key in ["GOOS", "GOARCH", "GOEXPERIMENT", "GODEBUG", "GOMAXPROCS"] { env.removeValue(forKey: key) }
        return env
    }

    /// O `-race` precisa de cgo, e o cgo, de um clang. Sem as Command Line Tools, o `/usr/bin/clang`
    /// é só um atalho que abre o instalador da Apple, então quem decide é o clang de verdade.
    public static let raceAvailable: Bool = [
        "/Library/Developer/CommandLineTools/usr/bin/clang",
        "/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang",
    ].contains { FileManager.default.isExecutableFile(atPath: $0) }

    public func environment(race: Bool = false) -> [String: String] { Self.environment(for: go, race: race) }

    /// Compara "1.27.5" com "1.25": negativo, zero ou positivo.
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
