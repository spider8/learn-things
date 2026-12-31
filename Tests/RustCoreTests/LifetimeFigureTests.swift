import LearnCore
import Testing
@testable import RustUI

@Suite(.enabled(if: toolchain != nil)) struct LifetimeFigureTests {
    @Test(arguments: AppLanguage.allCases) func overlapFailsWhereTheCompilerDoes(_ lang: AppLanguage) async throws {
        for function in [Overlap.Function.longest, .before] {
            for outside in [false, true] {
                let overlap = Overlap(function: function, usedOutside: outside), names = overlap.names(lang)
                let body = function == .longest
                    ? "if a.len() >= b.len() { a } else { b }"
                    : "match text.find(separator) { Some(i) => &text[..i], None => text }"
                // The program goes first, so the error's line is the figure's.
                let code = "fn main() {" + overlap.program(lang) + "}\n\n\(names.signature) { \(body) }"
                if overlap.compiles {
                    #expect(try await RustProbe.lines(code) == [function == .longest ? names.outerText : "name"])
                } else {
                    let error = try await RustProbe.error(code)
                    #expect(error.code == "E0597" && error.line == Overlap.call)
                }
            }
        }
    }

    @Test func elisionWritesWhatTheFigureShows() async throws {
        for example in Elision.Example.allCases {
            let elision = Elision(example: example)
            let body = example == .method ? "{ self.0.split(separator).next().unwrap() }" : example == .one ? "{ text }" : "{ if a.len() > b.len() { a } else { b } }"
            func program(_ signature: String) -> String {
                let function = signature + " " + body
                return "#![allow(unused, mismatched_lifetime_syntaxes)]\nstruct Phrase(String);\n" + (example == .method ? "impl Phrase { \(function) }" : function) + "\nfn main() {}"
            }
            if let explicit = elision.explicit {
                _ = try await RustProbe.output(program(elision.short))
                // With the other lifetime on the output, the body wouldn't satisfy the signature.
                _ = try await RustProbe.output(program(explicit))
                if example == .method {
                    let other = explicit.replacingOccurrences(of: "-> &'r1", with: "-> &'r2")
                    #expect(try await RustProbe.error(program(other)).message.contains("lifetime"))
                }
            } else {
                #expect(try await RustProbe.error(program(elision.short)).code == "E0106")
            }
        }
    }
}
