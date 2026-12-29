import LearnCore
import RustCore
import Testing
@testable import RustUI

@Suite(.enabled(if: toolchain != nil)) struct MacroFigureTests {
    /// O código gerado que a figura mostra constrói o mesmo mapa que a macro do capítulo.
    @Test func theExpansionIsWhatTheMacroWrites() async throws {
        let calls = (0...3).flatMap { count in [false, true].map { MapCall(count: count, trailing: $0) } }
        let checks = calls.map { call in
            """
            {
                let written: HashMap<&str, i32> = \(call.expansion().joined(separator: "\n"));
                let expanded: HashMap<&str, i32> = \(call.call(.pt));
                println!("{} {}", written.len(), written == expanded);
            }
            """
        }
        let printed = try await RustProbe.lines("""
        #![allow(unused)]
        use std::collections::HashMap;
        macro_rules! mapa {
            ( $( $chave:expr => $valor:expr ),* $(,)? ) => {{
                let mut m = std::collections::HashMap::new();
                $( m.insert($chave, $valor); )*
                m
            }};
        }
        macro_rules! dobro { ($x:expr) => { $x * 2 }; }

        fn main() {
        \(checks.joined(separator: "\n"))
            println!("{} {} {}", dobro!(\(DoubleCall.argument)), \(DoubleCall.rust.code), \(DoubleCall.pasted.code));
        }
        """)
        #expect(printed == calls.map { "\($0.count) true" } + ["\(DoubleCall.rust.value) \(DoubleCall.rust.value) \(DoubleCall.pasted.value)"])
    }
}

@Suite(.enabled(if: toolchain != nil)) struct UnsafeFigureTests {
    /// `dividir_mut` do capítulo com cada `meio`, com e sem o `assert!`, em Depuração e em Release.
    @Test(arguments: [false, true]) func splitCutAnswersLikeTheFunction(_ release: Bool) async throws {
        let program = """
        #![allow(unused)]
        fn split(items: &mut [i32], mid: usize, asserts: bool) -> (usize, usize) {
            if asserts { assert!(mid <= items.len()); }
            let len = items.len();
            // Só a conta: montar as slices com ela seria o comportamento indefinido da figura.
            (mid, len - mid)
        }

        fn main() {
            std::panic::set_hook(Box::new(|_| {}));
            for asserts in [true, false] {
                for mid in 0..=5 {
                    let mut items = [10, 20, 30, 40];
                    match std::panic::catch_unwind(move || split(&mut items, std::hint::black_box(mid), asserts)) {
                        Ok((left, right)) => println!("{left} {right}"),
                        Err(why) => println!("{}", why.downcast_ref::<&str>().unwrap()),
                    }
                }
            }
        }
        """
        let outcome = await RustRunner(toolchain: toolchain!).runProject(
            PlaygroundWorkspace(files: [PlaygroundFile(name: "main.rs", content: program)], activeFile: "main.rs", profile: release ? .release : .debug))
        let printed = try #require(outcome.process?.stdout).split(separator: "\n").map(String.init)
        let expected = [true, false].flatMap { asserts in
            (0...5).map { mid in
                switch SplitCut(mid: mid, asserts: asserts, release: release).outcome {
                case .halves(let left, let right): "\(left) \(right)"
                case .undefined(let left, let right): "\(left) \(right)"
                case .refused: "assertion failed: mid <= items.len()"
                case .overflow: "attempt to subtract with overflow"
                }
            }
        }
        #expect(printed == expected)
    }

    /// O programa do capítulo com duas `&mut` para o mesmo lugar dá os dois resultados que o texto diz.
    @Test(arguments: AppLanguage.allCases) func twoMutableReferencesChangeTheAnswerInRelease(_ lang: AppLanguage) async throws {
        let chapter = try #require(courses[lang]?.chapter(id: "unsafe"))
        let program = try #require(RustLanguage().examples(in: chapter.text).first { $0.source.contains("&raw mut n") })
        for (profile, expected) in [(BuildProfile.debug, "2 2\n"), (.release, "1 2\n")] {
            let outcome = await RustRunner(toolchain: toolchain!).runProject(
                PlaygroundWorkspace(files: [PlaygroundFile(name: "main.rs", content: program.source)], activeFile: "main.rs", profile: profile))
            #expect(outcome.process?.stdout == expected)
        }
    }
}
