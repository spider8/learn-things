import Foundation

/// What doesn't come with macOS and more than one course uses: Apple's Command Line Tools and
/// Homebrew. Everything is read on the spot, so what is installed with the app open counts.
public enum SystemTools {
    /// Without the Command Line Tools, `/usr/bin/cc`, `clang` and `git` are shims that open Apple's
    /// installer, so the real clang is what decides.
    public static var hasDeveloperTools: Bool {
        [
            "/Library/Developer/CommandLineTools/usr/bin/clang",
            "/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang",
        ].contains { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// Opens Apple's Command Line Tools installer.
    public static let developerToolsCommand = "xcode-select --install"

    public static var hasHomebrew: Bool {
        ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"].contains { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// The Homebrew installer, as brew.sh says to paste into Terminal. It also installs the Command
    /// Line Tools, if they are missing.
    public static let homebrewCommand = #"/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)""#

    /// What to paste into Terminal to install `formula` with Homebrew, with Homebrew itself first
    /// if it is missing. On a single line, with `&&`: a second pasted line would sit in Terminal's
    /// buffer and be read by the installer as the password or the Return it asks for. Right after
    /// the installer `brew` isn't on the PATH yet, hence the full path.
    public static func brewInstall(_ formula: String, homebrew: Bool = hasHomebrew) -> String {
        homebrew ? "brew install \(formula)" : homebrewCommand + " && /opt/homebrew/bin/brew install \(formula)"
    }
}
