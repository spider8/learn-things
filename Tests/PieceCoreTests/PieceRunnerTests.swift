import Foundation
import Testing
@testable import PieceCore
import LearnCore

/// A fake piece course, with nothing about networking: a counter. It proves the runner and the
/// harness don't depend on TCP.
private enum Counter {
    static let reference = """
    /* ---------- Checkpoint 1 ---------- */
    class Counter {
      // en: How many times inc was called.
      // pt: Quantas vezes inc foi chamado.
      private n = 0;
      inc(): void { this.n += 1; }
      value(): number { return this.n; }
    }
    """

    static let pieces = "var __reference = { Counter };\n"

    static let tests = """
    test('Starts at zero', (t, P) => {
      let c!: Counter;
      t.do('new Counter()', () => { c = new P.Counter(); });
      t.expect('value()', () => c.value(), 0);
    });

    test('Counts', (t, P) => {
      let c!: Counter;
      t.do('new Counter()', () => { c = new P.Counter(); });
      t.do('inc()', () => c.inc(), () => ({ n: c.value() }));
      t.do('inc()', () => c.inc(), () => ({ n: c.value() }));
      t.expect('value()', () => c.value(), 2);
    });
    """

    static let starter = "class Counter {\n  inc(): void {}\n  value(): number { return 0; }\n}\n"

    static let meta = """
    {"number": 1, "title": "Counter", "concept": "counting", "pieces": ["Counter"], "view": "dial",
     "summary": "Write `Counter`.", "hints": ["Keep a number."]}
    """

    /// The course's `checkpoints` folder, in a temporary folder.
    static func folder() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("piece-tests-\(UUID().uuidString)")
        let dir = root.appendingPathComponent("counter")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try meta.write(to: dir.appendingPathComponent("checkpoint.json"), atomically: true, encoding: .utf8)
        try starter.write(to: dir.appendingPathComponent("starter.ts"), atomically: true, encoding: .utf8)
        try tests.write(to: dir.appendingPathComponent("tests.ts"), atomically: true, encoding: .utf8)
        return root
    }

    static func book(_ language: AppLanguage) throws -> CheckpointBook {
        try CheckpointBook.load(folder: folder(), part: "one", badge: "Piece", reference: reference, language: language)
    }

    static let runner = PieceRunner(
        sucrase: try! String(contentsOf: LearnResources.sucrase, encoding: .utf8),
        references: [PieceScript(name: "counter", source: reference), PieceScript(name: "pieces", source: pieces)],
        harness: try! String(contentsOf: LearnResources.pieceHarness, encoding: .utf8)
    )
}

private func run(_ code: String, language: AppLanguage = .en) async throws -> [TestResult] {
    let checkpoint = try #require(try Counter.book(language).checkpoints.first)
    let outcome = await Counter.runner.test(checkpoint, code: code, language: language)
    guard case .ran(let results) = outcome else {
        Issue.record("tests did not run: \(outcome)")
        return []
    }
    return results
}

/// Each test runs with the learner's piece and with the reference one. Both take 0.6 s here:
/// together they exceed the 1 s deadline, and the test passes because each has its own deadline.
@Test func referenceDoesNotSpendTheStudentsTimeLimit() async throws {
    let slow = Counter.reference.replacingOccurrences(
        of: "private n = 0;",
        with: "private n = 0;\n  constructor() { const end = Date.now() + 600; while (Date.now() < end) {} }"
    )
    #expect(slow != Counter.reference)
    let runner = PieceRunner(
        sucrase: try String(contentsOf: LearnResources.sucrase, encoding: .utf8),
        references: [PieceScript(name: "counter", source: slow), PieceScript(name: "pieces", source: Counter.pieces)],
        harness: try String(contentsOf: LearnResources.pieceHarness, encoding: .utf8)
    )
    let checkpoint = try #require(try Counter.book(.en).checkpoints.first)
    guard case .ran(let results) = await runner.test(checkpoint, code: slow, language: .en) else {
        Issue.record("os testes não rodaram")
        return
    }
    #expect(results.map(\.outcome) == [.passed, .passed])
}

@Test(arguments: AppLanguage.allCases)
func bookCutsTheSolutionInTheLanguage(language: AppLanguage) throws {
    let checkpoint = try #require(try Counter.book(language).checkpoints.first)
    #expect(checkpoint.id == "counter")
    #expect(checkpoint.part == "one")
    #expect(checkpoint.badge == "Piece 1")
    #expect(checkpoint.view == "dial")
    #expect(checkpoint.fileName == "counter.ts")
    #expect(checkpoint.solution.hasPrefix("class Counter {\n"))
    #expect(checkpoint.solution.contains(language.t("// How many times", "// Quantas vezes")))
    #expect(!checkpoint.solution.contains(language.t("// pt:", "// en:")))
    #expect(!checkpoint.solution.contains("---------- Checkpoint"))
}

@Test func missingSectionIsAnError() {
    #expect(throws: CheckpointBook.LoadError.self) {
        try CheckpointBook.section(of: Counter.reference, checkpoint: 2, language: .en)
    }
}

@Test func exportedNamesComeFromTheReferenceList() async throws {
    let names = await Counter.runner.perform { try? Counter.runner.exportedNames() }
    #expect(names == ["Counter"])
}

@Test func solutionPassesAndStepsCarryBothSnapshots() async throws {
    let checkpoint = try #require(try Counter.book(.en).checkpoints.first)
    let runs = try await run(checkpoint.solution)
    #expect(runs.map(\.name) == ["Starts at zero", "Counts"])
    #expect(runs.allSatisfy { $0.passed })
    let shots = runs[1].steps.filter { $0.snap != nil }
    #expect(shots.map(\.snap) == [.object(["n": .number(1)]), .object(["n": .number(2)])])
    #expect(shots.map(\.ref) == shots.map(\.snap))
}

@Test func starterFailsOnAnExpectationWithTheReferenceAlongside() async throws {
    let runs = try await run(Counter.starter)
    let counts = try #require(runs.first { $0.name == "Counts" })
    #expect(counts.outcome == .failed)
    let step = try #require(counts.firstFailure)
    #expect(step.kind == .check)
    #expect(step.expected == "2")
    #expect(step.actual == "0")
    // The snapshot of the learner's piece and the reference's, side by side.
    let shot = try #require(counts.steps.first { $0.snap != nil })
    #expect(shot.snap == .object(["n": .number(0)]))
    #expect(shot.ref == .object(["n": .number(1)]))
}

@Test(arguments: AppLanguage.allCases)
func missingPieceSaysWhatIsMissing(language: AppLanguage) async throws {
    let runs = try await run("// nothing yet\n", language: language)
    #expect(runs.allSatisfy { !$0.passed })
    #expect(runs.first?.firstFailure?.error == language.t("ReferenceError: your file does not define Counter",
                                                          "ReferenceError: o seu arquivo não define Counter"))
}

@Test func exceptionPointsAtTheStudentsLine() async throws {
    let code = "class Counter {\n  inc(): void { throw new Error('no'); }\n  value(): number { return 0; }\n}\n"
    let runs = try await run(code)
    let step = try #require(runs.first { $0.name == "Counts" }?.firstFailure)
    #expect(step.label == "inc()")
    #expect(step.error == "Error: no")
    #expect(step.at?.file == "counter")
    #expect(step.at?.line == 2)
}

@Test func infiniteLoopTimesOutOnlyItsTest() async throws {
    let code = "class Counter {\n  inc(): void { while (true) {} }\n  value(): number { return 0; }\n}\n"
    let runs = try await run(code)
    #expect(runs.first { $0.name == "Starts at zero" }?.outcome == .passed)
    #expect(runs.first { $0.name == "Counts" }?.outcome == .timedOut)
}

@Test func syntaxErrorStopsBeforeTheTests() async throws {
    let checkpoint = try #require(try Counter.book(.en).checkpoints.first)
    let outcome = await Counter.runner.test(checkpoint, code: "class Counter {\n  inc() {\n", language: .en)
    guard case .compileFailed(let error) = outcome else {
        Issue.record("expected a compile error, got \(outcome)")
        return
    }
    #expect(error.file == "counter")
    #expect(error.line != nil)
}

@Test func namesAreListedBeforeRunning() async throws {
    let checkpoint = try #require(try Counter.book(.pt).checkpoints.first)
    let names = await Counter.runner.testNames(checkpoint, language: .pt)
    #expect(names == ["Starts at zero", "Counts"])
}

@Test func searchFindsTheStatementButNotTheHints() throws {
    let documents = try CheckpointBook.searchDocuments(in: Counter.folder())
    #expect(documents.map(\.target.route) == [Checkpoint.route("counter")])
    #expect(documents.first?.text.contains("Write Counter") == true)
    #expect(documents.first?.text.contains("Keep a number") == false)
}

/// Half of an emoji in a snapshot is a lone `\\ud83d`, which JSONDecoder refuses. The test passes
/// and the snapshot shows the code; a backslash that was already in the text stays the same.
@Test func halfAnEmojiInASnapshotDoesNotStopTheRun() async throws {
    let code = Counter.reference.replacingOccurrences(of: "return this.n;", with: #"return (this.n ? "\ud83d|\\ud83d|😀" : 0) as any;"#)
    let checkpoint = try #require(try Counter.book(.en).checkpoints.first)
    guard case .ran(let results) = await Counter.runner.test(checkpoint, code: code, language: .en) else {
        Issue.record("os testes não rodaram")
        return
    }
    #expect(results.map(\.name) == ["Starts at zero", "Counts"])
    #expect(results[1].steps.compactMap(\.snap).first == .object(["n": .string(#"\ud83d|\ud83d|😀"#)]))
}

/// Runs `tests` with `code` in place of the counter's tests.
private func run(_ tests: String, with code: String) async throws -> [TestResult] {
    let root = try Counter.folder()
    try tests.write(to: root.appendingPathComponent("counter/tests.ts"), atomically: true, encoding: .utf8)
    let book = try CheckpointBook.load(folder: root, part: "one", badge: "Piece", reference: Counter.reference, language: .en)
    let checkpoint = try #require(book.checkpoints.first)
    guard case .ran(let results) = await Counter.runner.test(checkpoint, code: code, language: .en) else {
        Issue.record("os testes não rodaram")
        return []
    }
    return results
}

/// A test that expects an error swallows the missing piece's: with an empty file, it came out green.
@Test func aTestThatCatchesDoesNotPassWithoutThePiece() async throws {
    let tests = """
    test('Refuses in a check', (t, P) => {
      t.expect('new Counter()', () => { try { new P.Counter(); return 'no error'; } catch { return 'error'; } }, 'error');
    });
    test('Refuses in a step', (t, P) => {
      t.do('new Counter()', () => { try { new P.Counter(); } catch {} });
    });
    test('Does not need the piece', (t, P) => { t.expect('1', () => 1, 1); });
    """
    let empty = try await run(tests, with: "// nothing")
    #expect(empty.map(\.passed) == [false, false, true])
    #expect(empty.prefix(2).allSatisfy { $0.firstFailure?.error?.contains("does not define Counter") == true }, "\(empty)")
    let refuses = try await run(tests, with: "class Counter { constructor() { throw new Error('no'); } }")
    #expect(refuses.allSatisfy { $0.passed })
}

/// A mistake in the code isn't the error the test expects; what the piece throws on purpose is.
@Test(arguments: [
    ("return missingName;", true), ("(undefined as any).split(' ');", true), ("(null as any).n = 1;", true),
    ("(this as any).nope();", true), ("const [a] = undefined as any;", true), ("const f = () => { f(); }; f();", true),
    ("throw new Error('no');", false), ("throw new TypeError('bad request line');", false), ("throw new RangeError('too big');", false),
])
func mistakesAreNotExpectedErrors(_ body: String, _ mistake: Bool) async throws {
    let tests = """
    test('Refuses', (t, P) => {
      t.expect('value()', () => {
        try { new P.Counter().value(); return 'no error'; }
        catch (e) { if (__tests.isMistake(e)) throw e; return 'error'; }
      }, 'error');
    });
    """
    let run = try #require(try await run(tests, with: "class Counter {\n  inc(): void {}\n  value(): any { \(body) }\n}").first)
    #expect(run.passed == !mistake, "\(run)")
}
