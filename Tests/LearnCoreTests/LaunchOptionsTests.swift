import Foundation
import Testing
@testable import LearnCore

struct LaunchOptionsTests {
    /// The `-chave valor` arguments reach the app as strings in UserDefaults.
    private func options(_ values: [String: String]) -> LaunchOptions {
        let suite = NSTemporaryDirectory() + "learn-things-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        for (key, value) in values { defaults.set(value, forKey: key) }
        return LaunchOptions(defaults: defaults)
    }

    @Test func nothingOnTheCommandLine() {
        let launch = options([:])
        #expect(launch.route == nil)
        #expect(launch.language == nil)
        #expect(launch.windowSize == nil)
        #expect(launch.test == nil)
        #expect(launch.step == nil)
        #expect(launch.view == nil)
        #expect(launch.explain == nil)
    }

    @Test func readsEveryOption() {
        let launch = options([
            "route": "sql/exercise:estoque-baixo", "lang": "PT", "appearance": "dark-hc", "window": "1160x680",
            "test": "solution", "anchor": "c01-e3", "scenario": "roteamento", "step": "40", "view": "tree",
            "toolchain": "missing", "shellcheck": "missing", "explain": "fake",
        ])
        #expect(launch.route == "sql/exercise:estoque-baixo")
        #expect(launch.language == .pt)
        #expect(launch.appearance == "dark-hc")
        #expect(launch.windowSize == CGSize(width: 1160, height: 680))
        #expect(launch.test == "solution")
        #expect(launch.anchor == "c01-e3")
        #expect(launch.scenario == "roteamento")
        #expect(launch.step == 40)
        #expect(launch.view == "tree")
        #expect(launch.toolchain == "missing")
        #expect(launch.shellcheck == "missing")
        #expect(launch.explain == "fake")
    }

    @Test func ignoresWhatItCannotRead() {
        #expect(options(["lang": "fr"]).language == nil)
        #expect(options(["window": "1160"]).windowSize == nil)
        #expect(options(["window": "widex680"]).windowSize == nil)
        // A `-step` that isn't a number counts as 0, as the TCP lab has always read it.
        #expect(options(["step": "x"]).step == 0)
    }
}
