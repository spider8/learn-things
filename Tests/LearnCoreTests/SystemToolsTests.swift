import Testing
@testable import LearnCore

struct SystemToolsTests {
    @Test func brewInstallIsTheFormulaWhenHomebrewIsThere() {
        #expect(SystemTools.brewInstall("postgresql@18", homebrew: true) == "brew install postgresql@18")
    }

    /// Colado no Terminal, tudo tem de caber numa linha: a segunda ficaria no buffer e o
    /// instalador do Homebrew a leria como a senha ou o Return que pede.
    @Test func withoutHomebrewItInstallsHomebrewFirstOnOneLine() {
        let command = SystemTools.brewInstall("postgresql@18", homebrew: false)
        #expect(!command.contains("\n"))
        #expect(command.hasPrefix(SystemTools.homebrewCommand + " && "))
        // Recém-instalado, o brew ainda não está no PATH daquele Terminal.
        #expect(command.hasSuffix("/opt/homebrew/bin/brew install postgresql@18"))
    }
}
