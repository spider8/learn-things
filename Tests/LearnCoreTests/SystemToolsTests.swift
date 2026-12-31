import Testing
@testable import LearnCore

struct SystemToolsTests {
    @Test func brewInstallIsTheFormulaWhenHomebrewIsThere() {
        #expect(SystemTools.brewInstall("postgresql@18", homebrew: true) == "brew install postgresql@18")
    }

    /// Pasted into Terminal, everything has to fit on one line: a second one would sit in the
    /// buffer and the Homebrew installer would read it as the password or the Return it asks for.
    @Test func withoutHomebrewItInstallsHomebrewFirstOnOneLine() {
        let command = SystemTools.brewInstall("postgresql@18", homebrew: false)
        #expect(!command.contains("\n"))
        #expect(command.hasPrefix(SystemTools.homebrewCommand + " && "))
        // Just installed, brew isn't on that Terminal's PATH yet.
        #expect(command.hasSuffix("/opt/homebrew/bin/brew install postgresql@18"))
    }
}
