import CodeCore
import LearnCore
import ShellCore
import Testing

/// O que as etapas dizem de cada comando, com os comandos rodados.
@Suite struct StageChanges {
    private func changes(_ stages: String...) async -> [StageChange] {
        let results = await ShellRunner(language: .pt).stages(PipelineTrace(preamble: "", stages: stages, sources: stages))
        return zip(results, results.dropFirst()).map { StageChange(from: $0.process?.stdout ?? "", to: $1.process?.stdout ?? "") }
    }

    @Test func eachCommandIsNamed() async {
        let list = await changes("printf 'b\\na\\nb\\n'", "sort", "sort", "uniq -c", "head -1")
        #expect(list.map(\.kind) == [.reordered, .same, .rewritten, .filtered])
        #expect(list.map(\.left) == [3, 3, 2, 1])
        #expect(list.last?.rows == [.passed("   1 a"), .dropped("   2 b")])
    }

    @Test func droppedLinesAreSummed() async {
        let list = await changes("seq 1 40", "grep 0", "tail -n +2")
        #expect(list[0].rows == [.dropped("1"), .dropped("2"), .gap(7), .passed("10"), .dropped("11"), .dropped("12"), .gap(7), .passed("20"),
                                 .dropped("21"), .dropped("22"), .gap(7), .passed("30"), .dropped("31"), .dropped("32"), .gap(7), .passed("40")])
        #expect(list[1].rows == [.dropped("10"), .passed("20"), .passed("30"), .passed("40")])
        let long = await changes("seq 1 40", "tail -n +4")
        #expect(long[0].rows == [.dropped("1"), .dropped("2"), .dropped("3")] + (4...11).map { .passed("\($0)") } + [.more(29)])
    }

    @Test func nothingLeftIsNotAFilter() async {
        let list = await changes("seq 1 3", "grep 9")
        #expect(list[0].kind == .rewritten && list[0].left == 0 && list[0].rows.isEmpty)
        #expect(StageChange(from: "a\n", to: "a").kind == .same)
        #expect(StageChange(from: String(repeating: "x", count: 3_000) + "\nb\n", to: "b\n").rows.isEmpty)
    }
}
