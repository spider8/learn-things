import CodeCore
import Foundation
import LearnCore
import RustCore
import Testing
@testable import RustUI

@Suite(.enabled(if: toolchain != nil)) struct ReviewFigureTests {
    @Test func theFourVersionsAnswerLikeTheStrips() async throws {
        let functions = MailboxRule.allCases.map { "|used: usize, capacity: usize| -> bool { \($0.body) }" }
        let printed = try await RustProbe.lines("""
        #![allow(unused)]
        fn main() {
            let versions: [fn(usize, usize) -> bool; \(functions.count)] = [\(functions.joined(separator: ", "))];
            for f in versions {
                println!("{:?}", (\(MailboxRule.inputs.lowerBound)..=\(MailboxRule.inputs.upperBound)).map(|n| f(n, \(MailboxRule.capacity))).collect::<Vec<_>>());
            }
        }
        """)
        #expect(printed == MailboxRule.allCases.map { rule in "\(MailboxRule.inputs.map(rule.accepts))" })
    }

    /// With one value on each side of the boundary, none escapes; in the middle of the range, almost all do.
    @Test func theBoundaryCatchesEveryMutant() {
        #expect(MailboxRule.mutants.allSatisfy { $0.isCaught(by: [9, 10]) })
        #expect(MailboxRule.mutants.filter { !$0.isCaught(by: [5, 12]) } == [.orEqual, .tooStrict])
        #expect(!MailboxRule.mutants.contains { $0.isCaught(by: [0, 1, 2, 3, 4, 5, 6, 7]) })
    }

    /// The chapter's own `ler` function answers each line of the figure.
    @Test(arguments: AppLanguage.allCases) func eachLineStopsWhereTheChapterSays(_ lang: AppLanguage) async throws {
        let chapter = try #require(courses[lang]?.chapter(id: "revisao"))
        let example = try #require(RustLanguage().examples(in: chapter.text).map(\.source).first { $0.contains("EmptyName") })
        let function = try #require(example.components(separatedBy: "fn main()").first)
        let samples = LineReading.samples(lang)
        let printed = try await RustProbe.lines(function + "fn main() { for line in \(samples) { println!(\"{:?}\", read(line)); } }")
        #expect(printed == samples.map { LineReading($0).answer })
    }

    /// The exercise's evaluator gives the same result; from the right, the math is what Rust does
    /// with parentheses.
    @Test func theExpressionsEvaluateLikeTheExercise() async throws {
        let solution = try #require(courses[.pt]?.exercises.first { $0.id == "proj-calculadora" }?.solution)
        let library = try #require(solution.components(separatedBy: "fn main()").first)
        let fair = Evaluation.Sample.allCases.filter { $0 != .minusFromTheRight }
        let calls = fair.map { "println!(\"{}\", evaluate(\"\($0.text)\").unwrap());" } + ["println!(\"{}\", 10 - (3 - 2));"]
        let printed = try await RustProbe.lines("#![allow(unused)]\n" + library + "fn main() { \(calls.joined(separator: "\n")) }")
        #expect(printed == (fair + [.minusFromTheRight]).map { Evaluation($0, .pt).result })
        #expect(printed == ["5", "14", "22.5", "9"])
        for sample in Evaluation.Sample.allCases {
            let run = Evaluation(sample, .pt), last = run.steps.last!
            #expect(last.read == run.tokens.count && last.frames.count == 1)
            #expect(last.nodes == Set(run.depth.keys), "every node has a place in the tree")
        }
    }

    @Test func theBatchesAreThoseOfChunks() async throws {
        let printed = try await RustProbe.lines("""
        fn main() {
            for files in 1..=8usize {
                for threads in 1..=8usize {
                    let list: Vec<usize> = (1..=files).collect();
                    println!("{:?}", list.chunks(files.div_ceil(threads)).map(|c| (c[0], c[c.len() - 1])).collect::<Vec<_>>());
                }
            }
        }
        """)
        let drawn = (1...8).flatMap { files in (1...8).map { Batches(files: files, threads: $0).batches.map { ($0.lowerBound, $0.upperBound) } } }
        #expect(printed == drawn.map { "\($0)" })
    }

    /// Money only vanishes with the unchecked way and a destination that doesn't exist.
    @Test func onlyTheUncheckedTransferLosesMoney() {
        for checks in [true, false] {
            for exists in [true, false] {
                let total = Transfer(checksTarget: checks, targetExists: exists, .pt).steps.last!.total
                #expect((total == 12_500) == (checks || exists))
            }
        }
    }
}
