import CryptoKit
import Foundation
import LearnCore
import LearnUI
import SwiftUI

/// A course's Playground. The Go and Shell ones are the same, single-file (`SingleFilePlayground`);
/// the Rust one has several files and Cargo, and lives in RustUI.
@MainActor
package protocol CoursePlayground: AnyObject {
    var app: CourseModel? { get set }
    /// An example as it came, or nothing: replacing the code loses none of the learner's work.
    var holdsOnlyAnExample: Bool { get }
    /// Replaces the Playground's code (with a chapter example) and opens the screen.
    func open(_ source: String)
    /// After the language switch, with progress already in the other one's file. What the learner
    /// wrote goes along (`carriesWork`) as long as they haven't touched the Playground there
    /// (`DraftCarrier`); otherwise, the one there stays. An example doesn't go: the other language
    /// has its own.
    func reload(language: AppLanguage, carriesWork: Bool)
    func reset()
    /// `-test` with the Playground screen open: puts the code in the editor, if one came, and runs it.
    func runAtLaunch(_ code: String?)
    /// The Playground menu, while the screen is open.
    var menu: MenuContent { get }
    var screen: AnyView { get }
    var inspector: AnyView { get }
    /// What the screen puts in the toolbar, for the path.
    var toolbarButtons: [ScreenButton] { get }
}

/// Decides whose the Playground is on a language switch. Each language keeps its own, and one
/// untouched since the last switch is an old copy of the other: a language only has code of its own
/// when the learner wrote in both.
@MainActor
package struct DraftCarrier {
    /// The digest of what both languages had at the last switch in which the code went along.
    private(set) var carried: String?

    package init(_ progress: ProgressStore) { carried = progress.playgroundCarried }

    /// `saved` is what the other language keeps, or `nil`; `isExample`, whether that is just an
    /// example. An example the learner put there in place of their own code stays.
    package func replaces(_ saved: String?, isExample: Bool, in progress: ProgressStore) -> Bool {
        guard let saved else { return true }
        return isExample && !progress.playgroundChosen || Self.digest(saved) == carried
    }

    /// The learner confirmed that their code, in this language, gives way to another. The copy left
    /// in the other language becomes the only one, and nothing coming from here covers it.
    package mutating func gaveUp(in progress: ProgressStore) {
        carried = nil
        progress.playgroundCarried = nil
        progress.playgroundChosen = true
    }

    /// Both languages ended up with the same Playground.
    package mutating func matched(_ draft: String, in progress: ProgressStore) {
        carried = Self.digest(draft)
        progress.playgroundCarried = carried
        progress.playgroundChosen = false
    }

    /// Each language kept its own: what the current one had already saved stands.
    package mutating func kept(in progress: ProgressStore) { carried = progress.playgroundCarried }

    private static func digest(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
