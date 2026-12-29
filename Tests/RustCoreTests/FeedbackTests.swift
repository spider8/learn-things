import CodeCore
import LearnCore
import Testing
@testable import RustCore

/// O que o aluno lê quando um teste reclama: em que caso, por quê e em que linha dele.
@Suite(.serialized) struct Feedback {
    private func results(_ id: String, _ code: String, in language: AppLanguage = .pt) async throws -> (results: [TestResult], warnings: [Diagnostic]) {
        let exercise = try #require(courses[language]!.exercise(id: id))
        let outcome = await RustRunner(toolchain: toolchain!, language: language).test(exercise, code: code)
        guard case .ran(let results, let warnings) = outcome else {
            Issue.record("\(id) não rodou: \(outcome)")
            return ([], [])
        }
        return (results, warnings)
    }

    /// Todo teste que entrega uma versão errada ao aluno diz qual é o defeito dela, e nenhum outro diz.
    @Test func everyWrongVersionHasAName() {
        var named = 0
        for exercise in graded where exercise.testSource.contains("#[should_panic]") {
            for test in exercise.tests {
                guard let code = exercise.testCode(of: test) else { continue }
                let version = TestOutput.wrongVersion(code)
                #expect((version != nil) == code.lines[0].contains("should_panic"), "\(exercise.tag) · \(test.title)")
                #expect(version?.hasSuffix(".") ?? true, "\(exercise.tag) · \(test.title)")
                named += version == nil ? 0 : 1
            }
        }
        #expect(named >= 40)
    }

    @Test(.enabled(if: toolchain != nil)) func anApprovedWrongVersionIsNamed() async throws {
        let pt = try await results("testar-capacidade", """
        fn verificar_capacidade(f: fn(usize, usize) -> bool) {
            assert!(f(3, 10));
            assert!(!f(12, 10));
        }
        """).results
        #expect(pt.map(\.passed) == [true, false, true, true, false])
        #expect(pt[1].message?.hasPrefix("As suas asserções aprovaram esta versão errada: aceita mais uma mensagem com a caixa exatamente cheia.") == true)
        #expect(pt[4].message?.contains("capacidade zero") == true)
        let en = try await results("testar-capacidade", """
        fn check_capacity(f: fn(usize, usize) -> bool) {
            assert!(f(3, 10));
        }
        """, in: .en).results
        #expect(en[1].message?.hasPrefix("Your assertions approved this wrong version: accepts one more message") == true)
    }

    @Test(.enabled(if: toolchain != nil)) func aPanicInTheStandardLibraryPointsToTheStudentsLine() async throws {
        let failed = try await results("soma-emprestada", """
        use std::thread;

        fn soma_em_duas(numeros: &[i32]) -> i64 {
            let (a, b) = numeros.split_at(numeros.len() / 2);
            thread::scope(|s| {
                let x = s.spawn(|| a.iter().sum::<i32>());
                let y = s.spawn(|| b.iter().sum::<i32>());
                x.join().unwrap() as i64 + y.join().unwrap() as i64
            })
        }
        """).results.filter { !$0.passed }
        let overflow = try #require(failed.first { $0.message?.contains("attempt to add with overflow") == true })
        #expect(overflow.location?.file == "soma_emprestada.rs" || overflow.location?.file == "soma-emprestada.rs")
        #expect(overflow.location.map { [6, 7].contains($0.line) } == true, "\(String(describing: overflow.location))")
        #expect(overflow.message?.contains("core/src/iter/traits/accum.rs") == true)
        #expect(failed.allSatisfy { $0.message?.contains("/rustc/") != true && $0.location?.file.contains("/rustc/") != true })
    }

    /// O enunciado de `bloco-unsafe` pede o comentário. Quem não o escreve é avisado, e continua passando.
    @Test(.enabled(if: toolchain != nil)) func aMissingSafetyCommentIsAWarning() async throws {
        func code(_ comment: String) -> String {
            "fn ler_ponteiro(valor: &i32) -> i32 {\n    let p: *const i32 = valor;\n    \(comment)\n    unsafe { *p }\n}\n"
        }
        for comment in ["", "// SAFETY:", "// lê o valor", "let _ = \"SAFETY: texto\";"] {
            let run = try await results("bloco-unsafe", code(comment))
            #expect(run.results.allSatisfy { $0.passed })
            #expect(run.warnings.count == 1 && run.warnings.first?.line == 4, "\(comment): \(run.warnings.map(\.message))")
            #expect(run.warnings.first?.message.contains("// SAFETY:") == true)
        }
        for comment in ["// SAFETY: `p` vem de uma referência.", "// Safety: ok", "/* SEGURANÇA: vem de &i32 */", "// SAFETY:\n    // `p` vem de `valor`."] {
            #expect(try await results("bloco-unsafe", code(comment)).warnings.isEmpty, "\(comment)")
        }
    }
}
