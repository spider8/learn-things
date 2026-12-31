import LearnCore
import LearnUI
import PieceCore
import SwiftUI

/// What a piece course provides to the checkpoint and reading screens. The course's `CourseModel`
/// implements it; the screens read everything through here, and what belongs only to the course
/// (the Reassembler's tape, "View in network", the lab) comes in through the slots.
@MainActor
package protocol PieceCourse: AnyObject {
    var language: AppLanguage { get }
    var progress: PieceProgressStore { get }
    /// The study journal, which also says which course this is (Explain's scope, the `ErrorReport`).
    var study: CourseStudy { get }
    var pieces: PieceRunner { get }
    /// The parts, in sidebar order.
    var parts: [PiecePart] { get }
    /// The reading open right now.
    var currentReading: Reading? { get }
    /// The checkpoint open right now.
    var currentCheckpoint: Checkpoint? { get }
    /// The section of the open reading to scroll to: from the panel's index, `-anchor` or search.
    var readingJump: String? { get set }

    func session(_ checkpoint: Checkpoint) -> CheckpointSession
    func openCheckpoint(_ id: String)
    func openReading(_ id: String)

    /// An extra action in the checkpoint's toolbar and menu, after "Show Solution".
    func extraAction(for checkpoint: Checkpoint) -> PieceAction?
    /// The shortcut in a reading's panel: the part's lab, or the screen its text uses.
    func practice(for reading: Reading) -> PieceAction?
    /// The course's drawing above a test's steps (the checkpoint's `view`), at step `step`, which
    /// is the last one with a snapshot up to the chosen step.
    func picture(for checkpoint: Checkpoint, run: TestResult, step: Int, scale: CGFloat) -> StepPicture?
    /// Under the names the learner's file defines, in the checkpoint panel: what the rest of the
    /// tests use.
    var referenceNote: String { get }
}

/// A course part: the readings and the pieces that come after them.
package struct PiecePart {
    package var book: CheckpointBook
    package var readings: [Reading]
    /// The name of the part's readings, in their eyebrow ("Fundamentos").
    package var readingsTitle: String
    /// At the end of the last reading, the sentence that points to the first piece and the card's label.
    package var readingsEnd: String
    package var startLabel: String
    /// Under the test summary when the part's last piece passes.
    package var finished: String
    /// "Experimente", in the panel of the part's readings.
    package var lab: PieceAction?
    /// An extra part, off the course path: finishing the previous part doesn't lead to it.
    package var isOptional: Bool

    package init(book: CheckpointBook, readings: [Reading], readingsTitle: String, readingsEnd: String, startLabel: String,
                 finished: String, lab: PieceAction?, isOptional: Bool = false) {
        self.book = book
        self.readings = readings
        self.readingsTitle = readingsTitle
        self.readingsEnd = readingsEnd
        self.startLabel = startLabel
        self.finished = finished
        self.lab = lab
        self.isOptional = isOptional
    }
}

/// The step after a solved piece, in the test summary.
package enum PieceNextStep {
    case piece(Checkpoint)
    /// The part is over, but `count` of its pieces haven't passed yet.
    case missing(Checkpoint, count: Int)
    /// The part is complete; `next` is the following one, if any.
    case partFinished(PiecePart, next: PiecePart?)
}

/// A button the course puts on a shared screen: label, symbol, tooltip and what it does.
package struct PieceAction {
    package var title: String
    /// In the menu, where items use title case ("View in Network").
    package var menuTitle: String
    package var symbol: String
    package var help: String?
    package var perform: @MainActor () -> Void

    package init(title: String, menuTitle: String? = nil, symbol: String, help: String? = nil, perform: @escaping @MainActor () -> Void) {
        self.title = title
        self.menuTitle = menuTitle ?? title
        self.symbol = symbol
        self.help = help
        self.perform = perform
    }
}

/// The drawing a course puts above a test's steps. The panel puts it beside the steps when there's
/// spare width, on top when there's spare height, and otherwise scrolling along with them.
package struct StepPicture {
    /// The width it needs to avoid scrolling sideways.
    package var natural: CGFloat
    /// The width it uses when the panel is wide.
    package var wide: CGFloat
    package var draw: (CGFloat) -> AnyView

    package init(natural: CGFloat, wide: CGFloat, draw: @escaping (CGFloat) -> AnyView) {
        self.natural = natural
        self.wide = wide
        self.draw = draw
    }
}

extension PieceCourse {
    package func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    package func practice(for reading: Reading) -> PieceAction? { part(of: reading)?.lab }

    package var allCheckpoints: [Checkpoint] { parts.flatMap(\.book.checkpoints) }

    /// A checkpoint's part: its neighbors, the "n of N" and the end of the part.
    package func part(of checkpoint: Checkpoint) -> PiecePart? {
        parts.first { $0.book.checkpoint(id: checkpoint.id) != nil }
    }

    package func part(of reading: Reading) -> PiecePart? {
        parts.first { $0.readings.contains(reading) }
    }

    /// The checkpoints of a checkpoint's part, in order.
    package func book(of checkpoint: Checkpoint) -> CheckpointBook {
        part(of: checkpoint)?.book ?? CheckpointBook(checkpoints: [checkpoint])
    }

    /// Readings and pieces in sidebar order, also from one part to the next.
    package var path: [CourseStep] {
        parts.flatMap { part in
            part.readings.map { CourseStep(key: Reading.route($0.id), title: $0.title) }
                + part.book.checkpoints.map { CourseStep(key: Checkpoint.route($0.id), title: $0.title) }
        }
    }

    package func open(step key: String) {
        let id = String(key.drop { $0 != ":" }.dropFirst())
        if key == Reading.route(id) { openReading(id) } else { openCheckpoint(id) }
    }

    /// The menu of the checkpoint or reading on screen; on other screens, none.
    package var screenMenu: MenuContent? {
        if let checkpoint = currentCheckpoint { return session(checkpoint).menu }
        return currentReading == nil ? nil : .chapter(language)
    }

    /// What to do after solving a checkpoint. The part's last piece only closes it when the others
    /// have passed too; before that, the step is the first one missing.
    package func nextStep(after checkpoint: Checkpoint) -> PieceNextStep? {
        guard let index = parts.firstIndex(where: { $0.book.checkpoint(id: checkpoint.id) != nil }) else { return nil }
        let part = parts[index]
        if let next = part.book.next(after: checkpoint.id) { return .piece(next) }
        let missing = part.book.checkpoints.filter { $0.id != checkpoint.id && !progress.progress($0.id).solved }
        if let first = missing.first { return .missing(first, count: missing.count) }
        return .partFinished(part, next: parts.dropFirst(index + 1).first { !$0.isOptional })
    }

    /// The chapters of a chapter's part.
    package func chapters(with reading: Reading) -> [Reading] {
        part(of: reading)?.readings ?? [reading]
    }

    /// The learner's pieces in the lab: the last version of each one that passed all tests.
    package var minePieces: [MinePiece] { progress.minePieces(allCheckpoints) }

    /// `-test solution` in the lab: all the checkpoints' solutions as the learner's pieces, solved
    /// and in use.
    package func installSolutions() {
        for checkpoint in allCheckpoints {
            progress.update(checkpoint.id) {
                $0.code = checkpoint.solution
                $0.solved = true
                $0.passingCode = checkpoint.solution
            }
        }
    }

    /// Runs once the tests of pieces solved in progress from before `passingCode`: one that passes
    /// now goes into the lab with the current code; one that doesn't keeps the reference until it
    /// passes again. Returns whether any went in.
    @discardableResult
    package func confirmSolvedPieces() async -> Bool {
        let language = language
        var changed = false
        for checkpoint in allCheckpoints {
            let saved = progress.progress(checkpoint.id)
            guard saved.needsPassingCheck, let code = saved.code else { continue }
            guard case .ran(let runs) = await pieces.test(checkpoint, code: code, language: language),
                  !runs.isEmpty, runs.allSatisfy(\.passed) else { continue }
            // Another language (another file) or other code while the tests were running: what
            // passed is no longer what's saved.
            guard language == self.language else { return changed }
            progress.update(checkpoint.id) {
                guard $0.needsPassingCheck, $0.code == code else { return }
                $0.passingCode = code
                changed = true
            }
        }
        return changed
    }
}
