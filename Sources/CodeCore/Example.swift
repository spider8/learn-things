import Foundation
import LearnCore

/// A code block of a chapter. The opening line says what to do with it (run, show the compile
/// error, only show), and some lines run without showing. Each language builds its own from the
/// opening and the body (`CodeLanguage.example`).
public struct CodeExample: Sendable, Hashable {
    public enum Mode: Sendable, Hashable {
        /// Runs.
        case run
        /// Compiles, but the compile error is the point of the example.
        case compileFail
        /// Only to read: a loose fragment, terminal output, pseudocode.
        case display
    }

    public let mode: Mode
    /// The whole opening, as it is in the Markdown: `rust,compile_fail,E0382`.
    public let info: String
    /// The opening's language: `rust`, `go`, `bash`, `text`.
    public let language: String
    /// What shows on the page.
    public let display: String
    /// What goes to the compiler or to bash, with the hidden lines and what the language adds (a
    /// `fn main`, the `package main`).
    public let source: String
    /// The program to open in the Playground.
    public let editable: String
    /// Ends in a panic on purpose (`should_panic`).
    public let panics: Bool
    /// Exists to show a warning (`aviso`).
    public let warns: Bool
    /// Ends with a status other than 0 on purpose (`falha`).
    public let fails: Bool
    /// The first error the example must produce, when the opening says it: a code (`E0382`) or a
    /// snippet of the message (`erro:declared and not used`).
    public let expectedError: String?
    /// When the last command is a pipeline: the stages, to see one at a time.
    public let pipeline: PipelineTrace?
    /// What the app put before the code on the first line of `source`.
    public let header: String
    /// For each line of `source`, the line of `display` it came from (counting from zero), or nil
    /// for the ones the app wrote and the hidden ones. Empty when the lines match one to one.
    public let shownLine: [Int?]

    public init(mode: Mode, info: String, language: String, display: String, source: String, editable: String? = nil,
                panics: Bool = false, warns: Bool = false, fails: Bool = false, expectedError: String? = nil,
                pipeline: PipelineTrace? = nil, header: String = "", shownLine: [Int?] = []) {
        self.mode = mode
        self.info = info
        self.language = language
        self.display = display
        self.source = source
        self.editable = editable ?? source
        self.panics = panics
        self.warns = warns
        self.fails = fails
        self.expectedError = expectedError
        self.pipeline = pipeline
        self.header = header
        self.shownLine = shownLine
    }

    /// A block that only shows: the text is the same on the page and in what would run.
    public static func displayOnly(info: String, language: String, body: String) -> CodeExample {
        CodeExample(mode: .display, info: info, language: language, display: body, source: body)
    }

    public var runnable: Bool { mode != .display }

    /// The words of the opening, without spaces: `["rust", "compile_fail", "E0382"]`.
    public static func tags(_ info: String) -> [String] {
        info.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    /// For each line of the body, its position among the ones that show, or nil if it is hidden.
    public static func visibleLines(_ lines: [String], hidden: (String) -> Bool) -> [Int?] {
        var shown: [Int?] = []
        var visible = 0
        for line in lines {
            shown.append(hidden(line) ? nil : visible)
            if !hidden(line) { visible += 1 }
        }
        return shown
    }
}
