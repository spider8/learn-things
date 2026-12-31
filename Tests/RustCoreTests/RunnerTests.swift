import Foundation
import Testing
import CodeCore
@testable import RustCore
import LearnCore

@Suite(.serialized) struct Runner {
    var runner: RustRunner? { toolchain.map { RustRunner(toolchain: $0, language: .pt) } }

    @Test(.enabled(if: toolchain != nil)) func runsAProgram() async {
        let outcome = await runner!.run("fn main() { println!(\"olá, {}\", 40 + 2); }")
        #expect(outcome.ran)
        #expect(outcome.process?.stdout == "olá, 42\n")
        #expect(outcome.process?.status == 0)
    }

    /// rustc compiles a library under the program's name, and opening it would be an error from
    /// inside the app.
    @Test(.enabled(if: toolchain != nil)) func aLibraryIsExplainedAndNotOpened() async {
        let outcome = await runner!.run("#![crate_type = \"lib\"]\n\npub fn dobro(n: i32) -> i32 { n * 2 }\n")
        #expect(!outcome.ran && outcome.errors.map(\.message) == ["Compilou, mas como biblioteca, que não roda: apague a linha #![crate_type]. Um programa precisa de uma fn main."])
    }

    @Test(.enabled(if: toolchain != nil)) func runsTestHarnessInPlayground() async {
        let passing = await runner!.run("""
        // rustc --test
        #[test]
        fn soma() {
            assert_eq!(2 + 2, 4);
        }
        """)
        #expect(passing.ran)
        #expect(passing.process?.status == 0)
        #expect(passing.process?.stdout.contains("test soma ... ok") == true)

        let failing = await runner!.run("""
        // rustc --test
        #[test]
        fn falha() {
            assert_eq!(2 + 2, 5);
        }
        """)
        #expect(failing.ran)
        #expect(failing.process?.status != 0)
        #expect(failing.process?.stdout.contains("test falha ... FAILED") == true)
    }

    @Test(.enabled(if: toolchain != nil)) func reportsCompileErrors() async throws {
        let outcome = await runner!.run("""
        fn main() {
            let s = String::from("oi");
            let t = s;
            println!("{s} {t}");
        }
        """)
        #expect(!outcome.ran)
        let error = try #require(outcome.errors.first)
        #expect(error.code == "E0382")
        #expect(error.line(in: "main.rs") == 4)
        #expect(error.rendered.contains("value borrowed here after move"))
        #expect(error.explanation?.isEmpty == false)
        #expect(ErrorGlossary.entry(error.code, in: .pt) != nil)
    }

    @Test(.enabled(if: toolchain != nil)) func hidesTheRustcBuildPath() async throws {
        let outcome = await runner!.run("fn main() { let s = fromat!(\"oi\"); }")
        let error = try #require(outcome.errors.first)
        #expect(error.rendered.contains("library/alloc/src/macros.rs"))
        #expect(!error.rendered.contains("/rustc/"))
    }

    @Test(.enabled(if: toolchain != nil)) func reportsPanics() async throws {
        let outcome = await runner!.run("""
        fn main() {
            let v = vec![1, 2, 3];
            let i = v.len();
            println!("{}", v[i]);
        }
        """)
        let panic = try #require(outcome.panic)
        #expect(panic.location?.line == 4)
        #expect(panic.message.contains("index out of bounds"))
        #expect(outcome.process?.status != 0)
    }

    @Test(.enabled(if: toolchain != nil)) func stopsEndlessPrograms() async {
        let outcome = await runner!.run("fn main() { loop { print!(\"x\"); } }")
        #expect(outcome.process?.timedOut == true || outcome.process?.truncated == true)
    }

    /// Each test's 3 s deadline is wall-clock and cuts off the loop; total time isn't measured
    /// here, because compilation takes however long the machine lets it. A deadline that doesn't
    /// cut hangs the run, and the test's time limit flags it.
    @Test(.enabled(if: toolchain != nil), .timeLimit(.minutes(2))) func stopsEndlessTests() async throws {
        let exercise = try #require(course.exercise(id: "variaveis1"))
        let outcome = await runner!.test(exercise, code: """
        fn count_to(n: u32) -> u32 {
            let mut c = 0;
            while c != n + 1 { c += 0; }
            c
        }
        """)
        guard case .ran(let results, _) = outcome else {
            Issue.record("did not run: \(outcome)")
            return
        }
        #expect(results.allSatisfy { $0.outcome == .timedOut })
    }

    /// libtest holds what `println!` prints, and whoever writes straight to the output gets past
    /// it: both fill the cap, and the result is the same.
    @Test(.enabled(if: toolchain != nil), .timeLimit(.minutes(2)),
          arguments: [#"println!("oi")"#, #"eprintln!("oi")"#, #"std::io::stdout().write_all(b"oi\n").unwrap()"#])
    func endlessPrintingIsNamed(_ print: String) async throws {
        let exercise = try #require(course.exercise(id: "variaveis1"))
        let outcome = await runner!.test(exercise, code: """
        #[allow(unused_imports)] use std::io::Write;
        fn count_to(_n: u32) -> u32 {
            loop { \(print); }
        }
        """)
        guard case .ran(let results, _) = outcome else {
            Issue.record("did not run: \(outcome)")
            return
        }
        #expect(results.allSatisfy { $0.outcome == .printedTooMuch && $0.output.contains("oi\noi\n") })
    }

    /// An out-of-bounds index in an `unsafe` kills the process with a signal, and the code alone
    /// (139) says nothing.
    @Test func aCrashSaysWhatHappened() {
        func message(_ status: Int32) -> String { TestOutput.failure(stdout: "", stderr: "", test: "x", status: status, language: .pt).message ?? "" }
        #expect(message(139).contains("(código 139). Isso é uma falha de segmentação"))
        #expect(message(138).contains("falha de segmentação"))
        #expect(message(134).contains("abort"))
        #expect(message(3).hasSuffix("(código 3)."))
    }

    /// The app appends a line of tests to the file: no error may cite that line, which the learner
    /// doesn't see.
    @Test(.enabled(if: toolchain != nil), arguments: [
        "fn main( {\n    let x =\n}\n", "fn main() {\n    let x = 1;\n", "fn main() {\n    let x = \"abc;\n}\n",
        "fn main() {}\n/* sem fim\n", "fn main() {}\n#[derive(Debug)]\n", "fn main() {}\nfn\n\n\n",
        "fn main() {\n    let x = (1;\n}",
    ])
    func errorsStayInTheStudentsLines(_ code: String) async throws {
        let exercise = try #require(course.exercise(id: "variaveis1"))
        guard case .compileFailed(let diagnostics) = await runner!.test(exercise, code: code, course: course) else {
            Issue.record("compilou: \(code)")
            return
        }
        let last = code.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "\n").count
        for error in diagnostics {
            #expect(error.line(in: exercise.fileName).map { $0 <= last } ?? true, "\(error.rendered)")
            #expect(!error.rendered.contains("cfg(test)"), "\(error.rendered)")
            for match in error.rendered.matches(of: /-->.*\.rs:(\d+):/) where error.rendered.contains(exercise.fileName) {
                #expect(Int(match.output.1)! <= last, "\(error.rendered)")
            }
        }
    }

    @Test(.enabled(if: toolchain != nil)) func readsAssertions() async throws {
        let exercise = try #require(course.exercise(id: "variaveis1"))
        let outcome = await runner!.test(exercise, code: """
        fn count_to(n: u32) -> u32 {
            println!("contando até {n}");
            n + 1
        }
        """)
        guard case .ran(let results, _) = outcome else {
            Issue.record("did not run: \(outcome)")
            return
        }
        let first = try #require(results.first)
        #expect(first.outcome == .failed)
        #expect(first.obtained == "4")
        #expect(first.expected == "3")
        #expect(first.output == "contando até 3")
        #expect(first.location?.file == "tests.rs")
        #expect(first.message?.hasPrefix("assertion") == true)
    }

    /// In English the test module is `tests`, and the learner's file has its own name.
    @Test(.enabled(if: toolchain != nil)) func readsAssertionsInEnglish() async throws {
        let exercise = try #require(courses[.en]!.exercise(id: "variaveis1"))
        #expect(exercise.fileName == "counter.rs")
        let outcome = await RustRunner(toolchain: toolchain!, language: .en).test(exercise, code: """
        fn count_to(n: u32) -> u32 {
            println!("counting to {n}");
            n + 1
        }
        """)
        guard case .ran(let results, _) = outcome else {
            Issue.record("did not run: \(outcome)")
            return
        }
        let first = try #require(results.first)
        #expect(first.outcome == .failed)
        #expect(first.obtained == "4")
        #expect(first.expected == "3")
        #expect(first.output == "counting to 3")
        #expect(first.location?.file == "tests.rs")
        #expect(first.test.title == "Counting to 3 gives 3")
    }
}

@Suite struct Examples {
    @Test func wrapsLooseCodeInMain() {
        let example = RustLanguage().example(info: "rust", body: "# let x = 1;\nprintln!(\"{x}\");")
        #expect(example.display == "println!(\"{x}\");")
        #expect(example.source == "fn main() {\nlet x = 1;\nprintln!(\"{x}\");\n}\n")
        #expect(example.mode == .run)
    }

    @Test func keepsAttributesVisible() {
        let example = RustLanguage().example(info: "rust,compile_fail", body: "#[derive(Debug)]\nstruct P;\nfn main() {}")
        #expect(example.display.hasPrefix("#[derive(Debug)]"))
        #expect(example.mode == .compileFail)
    }

    @Test func textIsNotRun() {
        #expect(RustLanguage().example(info: "text", body: "$ cargo run").mode == .display)
        #expect(RustLanguage().example(info: "rust,ignore", body: "x").mode == .display)
    }

    @Test func keepsTestHarnessWithoutMain() {
        let example = RustLanguage().example(info: "rust,playground", body: "// rustc --test\n#[test]\nfn ok() { assert!(true); }")
        #expect(RustLanguage.usesTestHarness(example.source))
        #expect(!example.source.contains("fn main()"))
        #expect(example.mode == .run)
    }
}

@Suite struct Highlighting {
    func kinds(_ code: String) -> [String: HighlightKind] {
        let ns = code as NSString
        return Dictionary(Highlighter.rust(code).map { (ns.substring(with: $0.range), $0.kind) }, uniquingKeysWith: { a, _ in a })
    }

    @Test func basics() {
        let k = kinds("fn soma<'a>(x: &'a str) -> i32 { println!(\"oi\"); let c = 'x'; 42 } // fim")
        #expect(k["fn"] == .keyword)
        #expect(k["'a"] == .lifetime)
        #expect(k["str"] == .type)
        #expect(k["println!"] == .macro)
        #expect(k["\"oi\""] == .string)
        #expect(k["'x'"] == .string)
        #expect(k["42"] == .number)
        #expect(k["// fim"] == .comment)
    }

    @Test func rawStringsAndAttributes() {
        let k = kinds("#[derive(Debug)]\nlet s = r#\"a \"b\"\"#;")
        #expect(k["#[derive(Debug)]"] == .attribute)
        #expect(k["r#\"a \"b\"\"#"] == .string)
    }
}

@Suite(.serialized) struct PlaygroundSuite {
    var runner: RustRunner? { toolchain.map { RustRunner(toolchain: $0, language: .pt) } }

    @Test func sanitizesModuleNamesAndDetectsDependencies() {
        #expect(PlaygroundWorkspace.sanitizeModuleFileName("stats") == "stats.rs")
        #expect(PlaygroundWorkspace.sanitizeModuleFileName("My_Mod.rs") == "my_mod.rs")
        #expect(PlaygroundWorkspace.sanitizeModuleFileName("main.rs") == nil)
        #expect(PlaygroundWorkspace.sanitizeModuleFileName("../escape.rs") == nil)
        #expect(PlaygroundWorkspace.sanitizeModuleFileName("123bad") == nil)
        #expect(PlaygroundWorkspace.sanitizeModuleFileName("") == nil)

        var ws = PlaygroundWorkspace.single("fn main() {}", engine: .cargo)
        #expect(!ws.hasExternalDependencies)
        ws.files[1].content += "serde = \"1\"\n"
        #expect(ws.hasExternalDependencies)
    }

    @Test func aRepeatedNameIsNotAnInvalidOne() {
        let workspace = PlaygroundWorkspace(files: [PlaygroundFile(name: "main.rs", content: ""), PlaygroundFile(name: "stats.rs", content: "")])
        #expect(workspace.hasModule(named: "main"))
        #expect(workspace.hasModule(named: " Stats.rs "))
        #expect(!workspace.hasModule(named: "1abc"))
    }

    @Test func writesValidCargoProjectToDisk() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-rust-export-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let ws = PlaygroundWorkspace(
            files: [
                PlaygroundFile(name: "main.rs", content: "fn main() {}\n"),
                PlaygroundFile(name: "util.rs", content: "pub fn n() -> i32 { 1 }\n"),
                PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml),
            ],
            engine: .cargo
        )
        try ws.writeCargoProject(to: dir)
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("Cargo.toml").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("src/main.rs").path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("src/util.rs").path))
    }

    @Test(.enabled(if: toolchain != nil)) func feedsStdinWithoutHangingOrSigpipe() async throws {
        let code = """
        use std::io::{self, BufRead};
        fn main() {
            let sum: i64 = io::stdin().lock().lines().map_while(Result::ok)
                .filter_map(|l| l.trim().parse::<i64>().ok())
                .sum();
            println!("{sum}");
        }
        """
        let outcome = await runner!.run(code, stdin: "10\n20\n12\n")
        #expect(outcome.ran)
        #expect(outcome.process?.stdout == "42\n")

        // A program that exits without reading standard input must not cause SIGPIPE or hang.
        let fastExit = await runner!.run("fn main() { println!(\"ok\"); }", stdin: String(repeating: "abc\n", count: 5000))
        #expect(fastExit.ran)
        #expect(fastExit.process?.stdout == "ok\n")
    }

    @Test(.enabled(if: toolchain != nil)) func runsMultiFileAndReportsModuleErrors() async throws {
        let ws = PlaygroundWorkspace(files: [
            PlaygroundFile(name: "main.rs", content: "mod calc;\nfn main() { println!(\"{}\", calc::dobro(21)); }\n"),
            PlaygroundFile(name: "calc.rs", content: "pub fn dobro(x: i32) -> i32 { x * 2 }\n"),
        ])
        let ok = await runner!.runProject(ws)
        #expect(ok.ran)
        #expect(ok.process?.stdout == "42\n")

        let broken = PlaygroundWorkspace(files: [
            PlaygroundFile(name: "main.rs", content: "mod calc;\nfn main() { let _ = calc::dobro(1); }\n"),
            PlaygroundFile(name: "calc.rs", content: "pub fn dobro(x: i32) -> i32 {\n    let y: &str = x;\n    y.len() as i32\n}\n"),
        ])
        let err = await runner!.runProject(broken)
        #expect(!err.ran)
        #expect(err.errors.first?.line(in: "calc.rs") == 2)
    }

    @Test(.enabled(if: toolchain?.cargo != nil)) func runsAndTestsCargoProject() async throws {
        let ws = PlaygroundWorkspace(
            files: [
                PlaygroundFile(name: "main.rs", content: """
                use std::io::{self, Read};
                fn main() {
                    let mut s = String::new();
                    let _ = io::stdin().read_to_string(&mut s);
                    println!("{}", playground::dobro(s.trim().parse().unwrap_or(0)));
                }
                """),
                PlaygroundFile(name: "lib.rs", content: """
                pub fn dobro(n: i32) -> i32 { n * 2 }
                #[cfg(test)]
                mod tests {
                    use super::*;
                    #[test]
                    fn funciona() { assert_eq!(dobro(21), 42); }
                }
                """),
                PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml),
            ],
            stdin: "21\n",
            engine: .cargo
        )
        let runOutcome = await runner!.runProject(ws, test: false)
        #expect(runOutcome.ran)
        #expect(runOutcome.process?.stdout == "42\n")

        let testOutcome = await runner!.runProject(ws, test: true)
        #expect(testOutcome.ran)
        #expect(testOutcome.process?.status == 0)
        #expect(testOutcome.process?.stdout.contains("test tests::funciona ... ok") == true)

        var bad = ws
        bad.files[1].content = "pub fn dobro(n: i32) -> i32 {\n    let s: i32 = \"err\";\n    n + s\n}\n"
        let errOutcome = await runner!.runProject(bad, test: false)
        #expect(!errOutcome.ran)
        #expect(errOutcome.errors.first?.line(in: "lib.rs") == 2)
    }

    @Test(.enabled(if: toolchain?.rustfmt != nil)) func formatsCodeWithRustfmt() async throws {
        let formatted = await runner!.format(.single("fn main(){let x=1+2;println!(\"{x}\");}"))
        guard case .formatted(let output) = formatted else {
            Issue.record("rustfmt falhou: \(formatted)")
            return
        }
        #expect(output.contains("let x = 1 + 2;"))
        #expect(output.contains("\n"))
    }

    /// rustfmt doesn't read a file with a syntax error: rustc is the one that explains, with the line.
    @Test(.enabled(if: toolchain?.rustfmt != nil)) func formatSaysWhereTheSyntaxBreaks() async throws {
        var workspace = PlaygroundWorkspace.single("mod outro;\nfn main() { outro::oi(); }\n")
        workspace.files.append(PlaygroundFile(name: "outro.rs", content: "pub fn oi() {\n    let x = 1\n    println!(\"{x}\");\n}\n"))
        workspace.activeFile = "outro.rs"
        guard case .unreadable(let outcome) = await runner!.format(workspace) else {
            Issue.record("rustfmt read a file with a semicolon missing")
            return
        }
        #expect(outcome.errors.first?.line(in: "outro.rs") == 2)
        #expect(outcome.errors.first?.message.contains("expected `;`") == true)
        workspace = .single("fn main() { let x = 1\nprintln!(\"{x}\");")
        guard case .unreadable(let unclosed) = await runner!.format(workspace) else {
            Issue.record("rustfmt read a file with the brace missing")
            return
        }
        #expect(unclosed.errors.contains { $0.message.contains("unclosed delimiter") && $0.line(in: "main.rs") != nil })
        // A type error is none of its business.
        guard case .formatted = await runner!.format(.single("fn main() { let x: i32 = \"a\"; }")) else {
            Issue.record("rustfmt refused a type error")
            return
        }
    }

    @Test(.enabled(if: toolchain?.cargo != nil && toolchain?.hasClippy == true)) func lintsProjectWithClippy() async throws {
        let ws = PlaygroundWorkspace.single("""
        fn main() {
            let v = vec![1, 2, 3];
            if v.len() == 0 {
                println!("empty");
            }
        }
        """, engine: .cargo)
        let outcome = await runner!.clippy(ws)
        // Clippy doesn't run the program: there is no output or run time to show.
        #expect(outcome.process == nil && outcome.errors.isEmpty)
        #expect(Set(outcome.warnings.map(\.rendered)).count == outcome.warnings.count, "aviso repetido: \(outcome.warnings.map(\.message))")
        #expect(outcome.warnings.contains { $0.lint?.contains("len_zero") == true || $0.message.contains("is_empty") })
    }

    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func everyExperimentRunsCleanly(_ language: AppLanguage) async throws {
        let runner = RustRunner(toolchain: toolchain!, language: language)
        let experiments = try PlaygroundExperiment.load(language)
        #expect(experiments.count >= 16)
        for exp in experiments {
            if exp.workspace.engine == .cargo, toolchain?.cargo == nil { continue }
            let outcome = await runner.runProject(exp.workspace, test: false)
            #expect(outcome.ran, "\(language.rawValue)/\(exp.id) did not compile: \(outcome.errors.map(\.rendered).joined(separator: "\n"))")
            #expect(outcome.warnings.isEmpty, "\(language.rawValue)/\(exp.id) teve avisos: \(outcome.warnings.map(\.message))")
            let process = try #require(outcome.process, "\(language.rawValue)/\(exp.id) has no process")
            if exp.expectPanic {
                #expect(outcome.panic != nil, "\(language.rawValue)/\(exp.id) should have panicked")
            } else {
                #expect(process.status == 0 && !process.timedOut, "\(language.rawValue)/\(exp.id) ended with \(process.status): \(process.stderr)")
                #expect(!process.stdout.isEmpty, "\(language.rawValue)/\(exp.id) printed nothing")
            }
            if exp.workspace.engine == .cargo {
                let tested = await runner.runProject(exp.workspace, test: true)
                #expect(tested.ran && tested.process?.status == 0, "\(language.rawValue)/\(exp.id) falhou em cargo test")
            }
        }
    }
}
