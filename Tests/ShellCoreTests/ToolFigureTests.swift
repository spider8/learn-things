import struct CodeCore.CodeExample
import Foundation
import LearnCore
import Testing
@testable import ShellCore
@testable import ShellUI

/// A repeatable draw: the same seed gives the same cases.
private struct Dice: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}

/// The guide figures compute what `grep`, `sed`, `awk`, `sort` and company would do. Here the Mac's
/// tools run with the same input, and the two have to agree.
@Suite struct ToolFigureFacts {
    static let runner = ShellRunner(language: .pt)

    /// Runs the script and returns what it printed, whatever the code.
    static func shell(_ code: String, files: [String: String] = [:], _ location: Testing.SourceLocation = #_sourceLocation) async throws -> String {
        let outcome = await runner.run(code, fileName: "figura.sh", files: files)
        return try #require(outcome.process, "não rodou: \(outcome.errors.map(\.message))", sourceLocation: location).stdout
    }

    /// Runs a list of commands in a single script, and returns each one's output followed by its code.
    static func answers(_ commands: [String], files: [String: String] = [:], _ location: Testing.SourceLocation = #_sourceLocation) async throws -> [String] {
        // In batches: a single script with all the commands would exceed the time limit of one run.
        var all: [String] = []
        for start in stride(from: 0, to: commands.count, by: 100) {
            let batch = commands[start..<min(start + 100, commands.count)]
            let script = batch.map { $0 + " 2>/dev/null\necho \"=$?\"\necho '%%'" }.joined(separator: "\n")
            let parts = try await shell(script, files: files, location).components(separatedBy: "%%\n").dropLast()
            try #require(parts.count == batch.count, sourceLocation: location)
            all += parts
        }
        return all
    }

    static func answer(_ lines: [String], _ status: Int) -> String { (lines + ["=\(status)"]).map { $0 + "\n" }.joined() }
    static func quoted(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'" }
    static func data(_ language: AppLanguage, _ name: String) throws -> String { try #require(courses[language]?.dataFiles[name]) }

    // MARK: grep

    @Test(arguments: AppLanguage.allCases)
    func logSampleIsTheCourseLog(_ language: AppLanguage) throws {
        #expect(try Self.data(language, "app.log") == LogSample.lines.map { $0 + "\n" }.joined())
    }

    @Test func grepOptionsMatchGrep() async throws {
        let lines = Array(LogSample.lines.prefix(9)), file = ["app.log": lines.map { $0 + "\n" }.joined()]
        for pattern in GrepSketch.patterns + ["1", "login", "an"] {
            let sketches = (0..<64).map { GrepSketch(pattern, .init(rawValue: $0), lines: lines) }
            let answers = try await Self.answers(sketches.map(\.command), files: file)
            for (sketch, answer) in zip(sketches, answers) { #expect(answer == Self.answer(sketch.output, try #require(sketch.status)), "\(sketch.command)") }
        }
    }

    /// Anything typed in the field: either the figure gets `grep`'s output and code right, or it
    /// says it doesn't know it.
    @Test func typedPatternsMatchGrep() async throws {
        let lines = Array(LogSample.lines.prefix(9)), file = ["app.log": lines.map { $0 + "\n" }.joined()]
        var random = Dice(seed: 8)
        let atoms = ["o", "n", "E", "R", "a", "0", "1", " ", "=", ".", ".", "*", "*", "[0-9]", "[a-e]", "[A-z]", "[a-C]", "[Z-a]", "[^ ]", "[[:upper:]]", "[]a]", "[", "]", "^", "$", "\\", "\\.", "\\*", "\\+", "+", "?", "{", "|", "(", "/", "\"", "-"]
        var patterns = ["o*", "x*", ".*", "^2026", "ms$", "[0-9]*ms", "[a", "[z-a]", "[C-a]", "[a-Z]", "[[:foo:]]", "a\\", "*", "a|x", "o+n", "a^b", "$o", "[\\w]", "[^]]", "^", "$"]
        patterns += (0..<500).map { _ in (0..<Int.random(in: 1...5, using: &random)).map { _ in atoms.randomElement(using: &random)! }.joined() }
        let sketches = patterns.enumerated().map { GrepSketch($1, .init(rawValue: $0 < 19 ? 0 : Int.random(in: 0..<64, using: &random)), lines: lines) }.filter { $0.status != nil }
        #expect(sketches.count > 250)
        let answers = try await Self.answers(sketches.map(\.command), files: file)
        for (sketch, answer) in zip(sketches, answers) { #expect(answer == Self.answer(sketch.output, try #require(sketch.status)), "\(sketch.command)") }

        for pattern in ["-x", "a'b", "o\\+n", "a\\|x", "\\bon", "\\<on", "a**", "[[.a.]]"] {
            let sketch = GrepSketch(pattern, [], lines: lines)
            #expect(sketch.status == nil && sketch.output.isEmpty, "\(pattern)")
        }
    }

    @Test func contextWindowsMatchGrep() async throws {
        let sketches = (0...4).flatMap { before in (0...4).map { ContextSketch(before: before, after: $0) } }
        let answers = try await Self.answers(sketches.map { "grep -n -B\($0.before) -A\($0.after) ERROR app.log | sed -E 's/^([0-9]+[:-]).*/\\1/'" },
                                             files: ["app.log": LogSample.lines.map { $0 + "\n" }.joined()])
        for (sketch, answer) in zip(sketches, answers) where sketch.before + sketch.after > 0 {
            #expect(answer == Self.answer(sketch.output, 0), "-B\(sketch.before) -A\(sketch.after)")
        }
        #expect(ContextSketch(before: 0, after: 0).output == ContextSketch.hits.map { "\($0):" })
    }

    // MARK: regex

    @Test(arguments: AppLanguage.allCases)
    func greedyExamplesMatchGrep(_ language: AppLanguage) async throws {
        let all = GreedyExample.all(language)
        let answers = try await Self.answers(all.map { "printf '%s\\n' \(Self.quoted($0.line)) | grep -oE \(Self.quoted($0.pattern))" })
        for (example, answer) in zip(all, answers) {
            let sketch = RegexSketch(example.pattern), chars = Array(example.line)
            #expect(sketch.steps(example.line) != nil, "passa do limite de passos: \(example)")
            #expect(answer == Self.answer(sketch.matches(example.line).filter { !$0.isEmpty }.map { String(chars[$0]) }, 0), "\(example)")
        }
    }

    /// Random patterns and lines. `sed` with `g` also marks the empty matches, which `grep -o` doesn't print.
    @Test(arguments: [true, false])
    func anyPatternMatchesLikeSed(_ extended: Bool) async throws {
        var random = Dice(seed: extended ? 11 : 12)
        let atoms = ["a", "b", "ab", ".", "[ab]", "[^a]", "[a-c]", "[A-b]", "[b-C]", "[[:alpha:]]", "[[:digit:]]", "1", " ", "\\."]
        let repeats = extended ? ["", "", "*", "+", "?", "{2}", "{1,2}", "{0,2}", "{2,}"] : ["", "", "*"]
        var cases: [(String, String)] = []
        while cases.count < 500 {
            var pattern = (0..<Int.random(in: 1...4, using: &random)).map { _ in atoms.randomElement(using: &random)! + repeats.randomElement(using: &random)! }.joined()
            if Int.random(in: 0..<6, using: &random) == 0 { pattern = "^" + pattern }
            if Int.random(in: 0..<6, using: &random) == 0 { pattern += "$" }
            let line = (0..<Int.random(in: 0...9, using: &random)).map { _ in ["a", "a", "b", "c", "1", " ", "."].randomElement(using: &random)! }.joined()
            #expect(RegexSketch(pattern, extended: extended).problem == nil, "\(pattern)")
            cases.append((pattern, line))
        }
        func marked(_ pattern: String, _ line: String) -> String {
            var chars = Array(line)
            if let first = RegexSketch(pattern, extended: extended).matches(line).first {
                chars.insert(">", at: first.upperBound)
                chars.insert("<", at: first.lowerBound)
            }
            return String(chars)
        }
        // Only the first match: what comes after an empty one differs from one program to another.
        let answers = try await Self.answers(cases.map { "printf '%s\\n' \(Self.quoted($0.1)) | sed \(extended ? "-E " : "")\(Self.quoted("s/\($0.0)/<&>/"))" })
        // macOS `sed` and `grep` get a rare case wrong: in `baabca`, `a[^a]*[a-z]a*` has to start
        // at the first `a`, and they start at the second. `awk`, with another engine, gets it
        // right, and breaks the tie.
        var odd: [Int] = []
        for (index, ((pattern, line), answer)) in zip(cases, answers).enumerated() where answer != Self.answer([marked(pattern, line)], 0) { odd.append(index) }
        #expect(odd.count <= 3, "\(odd.map { cases[$0] })")
        let judge = try await Self.answers(odd.map { "printf '%s\\n' \(Self.quoted(cases[$0].1)) | awk \(Self.quoted("{ sub(/\(cases[$0].0)/, \"<&>\") } 1"))" })
        for (index, answer) in zip(odd, judge) { #expect(answer == Self.answer([marked(cases[index].0, cases[index].1)], 0), "\(cases[index])") }
        let printed = try await Self.answers(cases.map { "printf '%s\\n' \(Self.quoted($0.1)) | grep -o\(extended ? "E" : "") -e \(Self.quoted($0.0)) | grep ." })
        for (index, ((pattern, line), answer)) in zip(cases, printed).enumerated() where !pattern.hasPrefix("^") && !odd.contains(index) {
            let chars = Array(line), found = RegexSketch(pattern, extended: extended).matches(line).filter { !$0.isEmpty }.map { String(chars[$0]) }
            #expect(answer == Self.answer(found, found.isEmpty ? 1 : 0), "grep -o \(pattern) em '\(line)'")
        }
    }

    @Test func patternReadingsMatchTheTools() async throws {
        let names = PatternReading.names, setup = "cd \"$(mktemp -d)\"; touch \(names.joined(separator: " "))\n"
        for pattern in PatternReading.patterns + ["[ab]*", "a.*", "?.txt", "[!a]*", "a+", "??", ".*", "[!]", "a^b", "[!ab]*", "*", "?", "a**", "a?+", "[b-a]*", "[A-Z]*", "[a-C]*", "[!A-B]*", "[a-z]*", "x*", "^a", "a]", "[a"] {
            let reading = PatternReading(pattern)
            let glob = try await Self.shell(setup + "printf '%s\\n' \(pattern)").split(separator: "\n").map(String.init)
            #expect(glob == reading.glob, "\(pattern)")
            for (way, flags) in [(PatternReading.Way.anywhere, "-E"), (.wholeLine, "-xE")] {
                let out = try await Self.shell("printf '%s\\n' \(names.joined(separator: " ")) | grep \(flags) -e '\(pattern)'; echo \"=${PIPESTATUS[1]}\"")
                let chosen = reading.regex.problem == nil ? names.filter { reading.hit(way, $0) != nil } : []
                #expect(out == Self.answer(chosen, reading.regex.problem != nil ? 2 : chosen.isEmpty ? 1 : 0), "grep \(flags) \(pattern)")
            }
            // The translation finds the same names as the glob. It is only missing where the range
            // depends on the language's order.
            guard let translation = reading.translation else {
                #expect(pattern.contains("-"), "\(pattern)")
                continue
            }
            let translated = try await Self.shell("printf '%s\\n' \(names.joined(separator: " ")) | grep -E -e \(Self.quoted(translation))").split(separator: "\n").map(String.init)
            #expect(Set(translated) == Set(glob).intersection(names), "\(translation)")
        }
        #expect(["[A-Z]*", "[a-C]*", "[a-B].txt"].allSatisfy { PatternReading($0).translation == nil })
        #expect(PatternReading("[A-Z]*").glob == ["b.txt"])
        for (pattern, char) in [("a|b", "|"), ("-a", "-"), ("{a,b}", "{"), ("a b", " "), ("'a'", "'"), ("a$x", "$")] as [(String, Character)] { #expect(PatternReading(pattern).unknown == char) }
    }

    @Test func addressWalkMatchesGrep() async throws {
        let texts = AddressWalk.samples + ["192.0.2.", "a.b.c.d", "1.2.3.4567", "1..2.3", "", "10.20.30.40 x"]
        let answers = try await Self.answers(texts.map { "printf '%s\\n' '\($0)' | grep -oE '\(AddressWalk.pattern)'" })
        for (text, answer) in zip(texts, answers) {
            let match = AddressWalk(text).match.map { String(Array(text)[$0]) }
            #expect(answer == Self.answer(match.map { [$0] } ?? [], match == nil ? 1 : 0), "\(text)")
        }
    }

    // MARK: sed

    @Test(arguments: AppLanguage.allCases)
    func gradeSampleIsCutFromTheCourseFile(_ language: AppLanguage) throws {
        let lines = try Self.data(language, "grades.txt").split(separator: "\n").prefix(4)
        #expect(lines.map { $0.split(separator: " ").prefix(2).joined(separator: " ") } == GradeSample.lines)
    }

    @Test func sedExamplesFitTheFigure() {
        for example in SedSketch.examples { #expect(SedSketch(example.script, quiet: example.quiet, input: GradeSample.lines).problem == nil, "\(example)") }
    }

    /// Random scripts with everything the drawing understands.
    @Test func anySedScriptMatchesSed() async throws {
        var random = Dice(seed: 21)
        let addresses = ["", "", "1", "2", "3", "$", "/a/", "/^b/", "1,2", "2,3", "3,1", "/a/,/o/", "2,/a/", "/r/,$", "2,2", "1!", "$!", "/a/!", "2,3!", "/n/,3!"]
        let commands = ["p", "d", "s/a/X/", "s/a/<&>/g", "s/[0-9]*$/!/", "s/\\n/+/", "s/o/0/p", "s/z*/-/g", "N", "h", "H", "g", "G", "x", "="]
        var cases = SedSketch.examples.map { ($0.script, $0.quiet) } + [("2q", false), ("$!N;s/\\n/ /", false), ("G;h", true), ("/bruno/,/bruno/p", true)]
        while cases.count < 500 {
            let script = (0..<Int.random(in: 1...3, using: &random)).map { _ in addresses.randomElement(using: &random)! + commands.randomElement(using: &random)! }.joined(separator: ";")
            // macOS `=` doesn't accept a range.
            if !script.contains(/,[^;]*=/) { cases.append((script, Bool.random(using: &random))) }
        }
        let sketches = cases.map { SedSketch($0.0, quiet: $0.1, input: GradeSample.lines) }
        let answers = try await Self.answers(cases.map { "sed \($0.1 ? "-n " : "")\(Self.quoted($0.0)) nomes.txt" }, files: ["nomes.txt": GradeSample.lines.map { $0 + "\n" }.joined()])
        for (sketch, answer) in zip(sketches, answers) where sketch.problem != .tooLong {
            #expect(sketch.problem == nil, "\(sketch.script)")
            #expect(answer == Self.answer(sketch.output, 0), "sed \(sketch.quiet ? "-n " : "")'\(sketch.script)'")
        }
    }

    @Test func groupSwapsMatchSed() async throws {
        let texts = GroupSwap.samples + [#"\3\3 & \1"#, "x", #"\&\\-\2"#, #"\4"#, "", #"\1\|\2"#, #"\0"#, #"\-"#, "/", #"\""#]
        let answers = try await Self.answers(texts.map { "echo \(GroupSwap.line) | sed -E \(Self.quoted("s|\(GroupSwap.pattern)|\($0)|"))" })
        for (text, answer) in zip(texts, answers) {
            let swap = GroupSwap(text)
            #expect(swap.unknown == nil)
            #expect(answer == (swap.missing == nil ? Self.answer([swap.output], 0) : Self.answer([], 1)), "\(text)")
        }
        for (text, unknown) in [("a|b", "|"), (#"\1\"#, #"\"#), (#"\n"#, #"\n"#), ("'", "'")] { #expect(GroupSwap(text).unknown == unknown) }
    }

    @Test func rangesOpenAndCloseLikeSed() async throws {
        var random = Dice(seed: 5)
        let all = [RangeSketch.sample] + (0..<150).map { _ in (0..<10).map { _ in RangeSketch.Line.allCases.randomElement(using: &random)! } }
        let words: [RangeSketch.Line: String] = [.plain: "x", .start: "INI", .end: "FIM", .both: "INI FIM"]
        let answers = try await Self.answers(all.map { "printf '%s\\n' \($0.enumerated().map { "'\($0) \(words[$1]!)'" }.joined(separator: " ")) | sed -n '/INI/,/FIM/p' | cut -c1" })
        for (lines, answer) in zip(all, answers) {
            let printed = RangeSketch(lines).rows.enumerated().filter(\.element.prints).map { "\($0.offset)" }
            #expect(answer == Self.answer(printed, 0), "\(lines)")
        }
    }

    // MARK: awk

    @Test(arguments: AppLanguage.allCases)
    func recordsAreCutAndRebuiltLikeAwk(_ language: AppLanguage) async throws {
        var sketches: [RecordSketch] = []
        for comma in [true, false] {
            for line in [RecordSketch.sample(comma: comma, language), "", " ", "a", "a,,b", ",a,", "a  b , c", "  x,y  "] {
                for semicolon in [true, false] {
                    for action in RecordSketch.Action.allCases {
                        for number in 0...7 { sketches.append(RecordSketch(line, comma: comma, semicolon: semicolon, action: action, number: number)) }
                    }
                }
            }
        }
        let answers = try await Self.answers(sketches.map { sketch in
            "printf '%s\\n' \(Self.quoted(sketch.line)) | " + sketch.command.replacingOccurrences(of: "print }", with: "print; printf \"%s|%s\\n\", NF, $\(sketch.number) }")
        })
        for (sketch, answer) in zip(sketches, answers) {
            #expect(answer == Self.answer([sketch.record, "\(sketch.fields.count)|\(sketch.value)"], 0), "\(sketch.command) em '\(sketch.line)'")
        }
        #expect(RecordSketch.sample(comma: true, language) == (try Self.data(language, "sales.csv")).split(separator: "\n")[1])
    }

    @Test(arguments: AppLanguage.allCases)
    func tallyMatchesAwk(_ language: AppLanguage) async throws {
        let name = "sales.csv", file = [name: try Self.data(language, name)], all = TallySketch.sales(language)
        for counts in [true, false] {
            for limit in [6, 20] {
                let sketch = TallySketch(sales: Array(all.prefix(limit)), counts: counts)
                let out = try await Self.shell("awk -F, 'NR > 1 && NR <= \(limit + 1) { q[$2]\(counts ? "++" : " += $4") } END { for (r in q) print r, q[r] }' \(name)", files: file)
                #expect(out == sketch.output.map { "\($0.key) \($0.value)\n" }.joined())
            }
        }
    }

    // MARK: sort, uniq and comm

    @Test(arguments: AppLanguage.allCases)
    func keysSortLikeSort(_ language: AppLanguage) async throws {
        let sales = try Self.data(language, "sales.csv").split(separator: "\n").dropFirst().map(String.init), lines = KeySort.sample(language)
        #expect(lines == sales.filter { sale in lines.contains(sale) })
        // The whole English file has `pencil,` and `pencil-case`: the order of hyphen and comma
        // follows the system language.
        for all in language == .pt ? [lines, sales] : [lines] {
            let sketches = KeySort.First.allCases.flatMap { first in KeySort.Second.allCases.map { KeySort(all, first: first, second: $0) } }
            let answers = try await Self.answers(sketches.map { "sort -t, \($0.flags) linhas.csv" }, files: ["linhas.csv": all.map { $0 + "\n" }.joined()])
            for (sketch, answer) in zip(sketches, answers) { #expect(answer == Self.answer(sketch.order.map { all[$0] }, 0), "\(sketch.flags)") }
        }
    }

    @Test(arguments: AppLanguage.allCases)
    func neighborsCountLikeUniq(_ language: AppLanguage) async throws {
        var random = Dice(seed: 9)
        let lists = [NeighborCount.sample(language)] + (0..<40).map { _ in (0..<8).map { _ in ["a", "b", "c"].randomElement(using: &random)! } }
        for sorted in [true, false] {
            for mode in NeighborCount.Mode.allCases {
                let answers = try await Self.answers(lists.map { "printf '%s\\n' \($0.joined(separator: " ")) \(sorted ? "| sort " : "")| \(NeighborCount.commands[mode.rawValue]) | sed 's/^ *//'" })
                for (list, answer) in zip(lists, answers) { #expect(answer == Self.answer(NeighborCount(list, sorted: sorted, mode: mode).output, 0), "\(list) \(mode)") }
            }
        }
    }

    @Test func columnsFallLikeComm() async throws {
        var random = Dice(seed: 13)
        let sketches = (0..<200).map { _ in
            CommSketch(first: Set((0..<5).filter { _ in Bool.random(using: &random) }), second: Set((0..<5).filter { _ in Bool.random(using: &random) }), hidden: Set((1...3).filter { _ in Bool.random(using: &random) }))
        }
        let file = { (names: Set<Int>) in "<(printf '%s' \(Self.quoted(names.sorted().map { CommSketch.names[$0] + "\n" }.joined())))" }
        let answers = try await Self.answers(sketches.map { "comm\($0.flags) \(file($0.first)) \(file($0.second))" })
        for (sketch, answer) in zip(sketches, answers) { #expect(answer == Self.answer(sketch.output, 0), "\(sketch)") }
    }

    // MARK: find and xargs

    /// The figure's folder, created as in the guide examples.
    static func folder(_ entries: [FindSketch.Entry]) -> String {
        entries.map { $0.isFolder ? "mkdir -p \(quoted($0.path))" : "head -c \($0.size) /dev/zero > \(quoted($0.path))" }.joined(separator: "\n") + "\n"
    }

    @Test func walkPrintsWhatFindPrints() async throws {
        let setup = Self.folder(FindSketch.folder), root = "photos", trash = FindSketch.trash
        for command in FindSketch.Command.allCases {
            let sketch = FindSketch(command)
            let lines = try await Self.shell(setup + FindSketch.text(command)).split(separator: "\n").map(String.init)
            #expect(Set(lines) == Set(zip(sketch.entries, sketch.visits).filter { $1 == .printed }.map(\.0.path)), "\(command)")
            // A `-print` ahead of everything shows where it goes.
            let visit = switch command {
            case .shallow: "-maxdepth 1 -print"
            case .prune, .pruneOnly: "-print -path \(trash) -prune"
            default: "-print"
            }
            let visited = try await Self.shell(setup + "find \(root) \(visit)").split(separator: "\n").map(String.init)
            #expect(Set(visited) == Set(zip(sketch.entries, sketch.visits).filter { $1 != .skipped }.map(\.0.path)), "\(command)")
        }
    }

    /// The folder drawn is the one the guide creates in the hidden lines.
    @Test(arguments: AppLanguage.allCases)
    func walkUsesTheFolderOfTheGuide(_ language: AppLanguage) async throws {
        let chapter = try #require(courses[language]?.chapter(id: "find-xargs")), root = "photos"
        let example = try #require(ShellLanguage().examples(in: chapter.text).first { $0.source.contains("find \(root) | sort") })
        let out = try await Self.shell(example.source).split(separator: "\n").map(String.init)
        #expect(Set(out) == Set(FindSketch.folder.map(\.path)))
    }

    @Test func callsAreCountedLikeFindAndXargs() async throws {
        for files in [2, 10, 100, 250] {
            let setup = "mkdir m; cd m; seq 1 \(files) | xargs touch; cd ..\n"
            let each = try await Self.shell(setup + "find m -type f -exec echo x \\; | wc -l")
            let hundred = try await Self.shell(setup + "find m -type f -print0 | xargs -0 -n 100 echo | wc -l")
            let all = try await Self.shell(setup + "find m -type f -exec echo {} + | wc -l")
            #expect([each, hundred, all].map { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } == ExecWay.allCases.map { $0.calls(files) })
        }
    }

    @Test func batchesMatchXargs() async throws {
        var random = Dice(seed: 17)
        let bits = ["a", "b", " ", " ", "'", "\"", "\\", "c.jpg", "é"]
        let lists = XargsSketch.names.map { ["x.jpg", $0, "y.jpg"] } + (0..<250).map { _ in ["x.jpg", (0..<Int.random(in: 1...6, using: &random)).map { _ in bits.randomElement(using: &random)! }.joined(), "y.jpg"] }
        for mode in XargsSketch.Mode.allCases {
            let flags = ["", "-0 ", "-n 2 ", "-I {} "][mode.rawValue], tail = mode == .each ? " {}" : ""
            let answers = try await Self.answers(lists.map { "printf '%s\\\(mode == .null ? "0" : "n")' \($0.map(Self.quoted).joined(separator: " ")) | xargs \(flags)bash -c 'printf \"[%s]\" \"$@\"; echo' _\(tail)" })
            for (list, answer) in zip(lists, answers) {
                let sketch = XargsSketch(list, mode: mode)
                #expect(answer == Self.answer(sketch.calls.map { $0.map { "[\($0)]" }.joined() }, sketch.unterminated ? 1 : 0), "\(mode) \(list)")
            }
        }
    }

    // MARK: cut, join, tr, head and tail

    @Test func fieldsMatchTheTools() async throws {
        var random = Dice(seed: 23)
        let lines = ["   3 Centro-Oeste", "ana  admin zsh", "", " ", "sem-nada"] + (0..<60).map { _ in String((0..<Int.random(in: 1...14, using: &random)).map { _ in "ab  -".randomElement(using: &random)! }) }
        for way in FieldSplit.Way.allCases {
            for field in [1, 2, 3, 5] {
                let answers = try await Self.answers(lines.map { "printf '%s\\n' \(Self.quoted($0)) | \(FieldSplit.command(way, field))" })
                for (line, answer) in zip(lines, answers) {
                    #expect(answer == Self.answer([FieldSplit(line, way: way).output(field)], 0), "\(way) \(field) \(line)")
                }
            }
        }
    }

    @Test(arguments: AppLanguage.allCases)
    func pointersMatchJoin(_ language: AppLanguage) async throws {
        let cities = JoinSketch.cities(language), keys = JoinSketch.keys
        #expect(try Self.data(language, "grades.txt").split(separator: "\n").map { String($0.split(separator: " ")[0]) } == keys)
        var random = Dice(seed: 29)
        let lists = [cities.map(\.key), cities.map(\.key).sorted()] + (0..<80).map { _ in Array(keys.shuffled(using: &random).prefix(Int.random(in: 1...6, using: &random))) }
        let answers = try await Self.answers(lists.map { "join <(printf '%s\\n' \(keys.joined(separator: " "))) <(printf '%s\\n' \($0.joined(separator: " ")))" })
        for (list, answer) in zip(lists, answers) {
            #expect(answer == Self.answer(JoinSketch(keys, list).matched(99), 0), "\(list)")
        }
    }

    @Test(arguments: AppLanguage.allCases)
    func lettersMatchTr(_ language: AppLanguage) async throws {
        var random = Dice(seed: 31)
        func word(_ letters: String, _ length: ClosedRange<Int>) -> String { String((0..<Int.random(in: length, using: &random)).map { _ in letters.randomElement(using: &random)! }) }
        var cases = TrSketch.examples(language)
        for _ in 0..<120 {
            let ranged = Bool.random(using: &random)
            cases.append(.init(job: .replace, from: ranged ? "a-d" : word("abcde", 1...5), to: word("ABCDE", 1...5), input: word("abcdefg", 0...8)))
            cases.append(.init(job: .squeeze, from: ranged ? "b-c" : word("abc", 1...2), to: "", input: word("abc", 0...8)))
            cases.append(.init(job: .delete, from: ranged ? "a-b" : word("abc", 1...2), to: "", input: word("abcd", 0...8)))
        }
        let answers = try await Self.answers(cases.map { "echo '\($0.input)' | \($0.command)" })
        for (example, answer) in zip(cases, answers) {
            #expect(answer == Self.answer([String(TrSketch(example.job, example.from, example.to, input: example.input).output)], 0), "\(example.command) \(example.input)")
        }
    }

    @Test func rangesMatchHeadAndTail() async throws {
        let cuts = (1...12).flatMap { first in (first...16).map { LineCut(count: 12, first: first, last: $0) } }
        let one = try await Self.answers(cuts.map { "seq 1 12 | tail -n +\($0.first) | head -n \($0.length)" })
        let two = try await Self.answers(cuts.map { "seq 1 12 | head -n \($0.last) | tail -n \($0.length)" })
        for (index, cut) in cuts.enumerated() {
            #expect(one[index] == Self.answer(cut.tailHead.map(String.init), 0))
            #expect(two[index] == Self.answer(cut.headTail.map(String.init), 0))
            #expect(cut.tailHead == cut.wanted)
        }
    }
}

/// In a narrow column the `grep` line is clipped, and the clipping can't take away what it found.
@Test func aClippedLineStillShowsWhatWasFound() {
    for pattern in ["on", "timeout", "action=[a-z]*", "2026"] {
        let sketch = GrepSketch(pattern, [], lines: LogSample.lines)
        for (line, hits) in zip(sketch.lines, sketch.hits) {
            guard let hit = hits.first else { continue }
            for per in [24, 34, 60] {
                // When one side is clipped, the letter at that end turns into an ellipsis.
                let start = TextRail.start(of: hit, in: line.count, per: per), end = min(start + per, line.count)
                let first = start == 0 ? 0 : start + 1, last = end < line.count ? end - 1 : end
                #expect(start >= 0 && first <= hit.lowerBound && hit.upperBound <= last, "\(pattern), \(per): \(line)")
            }
        }
    }
    #expect(TextRail.start(of: nil, in: 80, per: 34) == 0)
    #expect(TextRail.start(of: 4..<6, in: 80, per: 34) == 0)
}
