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
                    : "match \(lang.t("text", "texto")).find(\(lang.t("separator", "separador"))) { Some(i) => &\(lang.t("text", "texto"))[..i], None => \(lang.t("text", "texto")) }"
                // O programa vai primeiro, para a linha do erro ser a da figura.
                let code = "fn main() {" + overlap.program(lang) + "}\n\n\(names.signature) { \(body) }"
                if overlap.compiles {
                    #expect(try await RustProbe.lines(code) == [function == .longest ? names.outerText : lang.t("name", "nome")])
                } else {
                    let error = try await RustProbe.error(code)
                    #expect(error.code == "E0597" && error.line == Overlap.call)
                }
            }
        }
    }

    @Test func elisionWritesWhatTheFigureShows() async throws {
        for example in Elision.Example.allCases {
            let elision = Elision(example: example, lang: .pt)
            let body = example == .method ? "{ self.0.split(separador).next().unwrap() }" : example == .one ? "{ texto }" : "{ if a.len() > b.len() { a } else { b } }"
            func program(_ signature: String) -> String {
                let function = signature + " " + body
                return "#![allow(unused, mismatched_lifetime_syntaxes)]\nstruct Frase(String);\n" + (example == .method ? "impl Frase { \(function) }" : function) + "\nfn main() {}"
            }
            if let explicit = elision.explicit {
                _ = try await RustProbe.output(program(elision.short))
                // Com o outro lifetime na saída, o corpo não cumpriria a assinatura.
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
