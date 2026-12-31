import Foundation
import LearnCore
import Testing
@testable import ShellCore
@testable import ShellUI

/// Each figure states what bash does. Here bash does it for real, and the two have to agree.
@Suite struct ShellFigureFacts {
    static let runner = ShellRunner(language: .pt)

    /// Runs a script that ends with 0 and returns what it printed.
    static func bash(_ code: String, files: [String: String] = [:], _ location: SourceLocation = #_sourceLocation) async throws -> String {
        let outcome = await runner.run(code, fileName: "figura.sh", files: files)
        let process = try #require(outcome.process, "não rodou: \(outcome.errors.map(\.message))", sourceLocation: location)
        #expect(process.status == 0, "terminou com \(process.status): \(process.stderr)", sourceLocation: location)
        return process.stdout
    }

    /// Prints each argument between brackets, and the empty list as `(0)`.
    static let argv = #"argv() { [ $# -eq 0 ] && printf '(0)'; local a; for a in "$@"; do printf '[%s]' "$a"; done; echo; }"# + "\n"

    static func brackets(_ words: [String]) -> String { words.isEmpty ? "(0)" : words.map { "[\($0)]" }.joined() }

    /// Any command line as text of a script: in single quotes.
    static func quoted(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'" }

    // MARK: ola-shell

    @Test(arguments: AppLanguage.allCases)
    func lineSamplesMatchBash(_ language: AppLanguage) async throws {
        for sample in LineSketch.samples(language) {
            let sketch = LineSketch(sample)
            #expect(sketch.problem == nil)
            #expect(try await Self.bash(sample) == sketch.output.map { $0 + "\n" }, "\(sample)")
        }
    }

    /// Random lines with everything the figure understands. The `;` becomes the move from one
    /// command to the next.
    @Test func anyLineIsCutLikeBash() async throws {
        var random = SeededGenerator(seed: 7)
        let pieces = ["a", "bc", " ", "  ", "\"", "'", "\\", ";", "ç", "-n", "\"x y\"", "' '", "\\ ", "\"\\\"\"", "''"]
        var lines: [(String, LineSketch)] = []
        while lines.count < 400 {
            let line = "argv " + (0..<Int.random(in: 1...9, using: &random)).map { _ in pieces.randomElement(using: &random)! }.joined()
            let sketch = LineSketch(line)
            guard sketch.problem == nil, !line.hasSuffix("\\"), sketch.commands.allSatisfy({ $0.first == "argv" }) else { continue }
            lines.append((line, sketch))
        }
        let output = try await Self.bash(Self.argv + lines.map(\.0).joined(separator: "\necho --\n"))
        let answers = output.components(separatedBy: "--\n")
        #expect(answers.count == lines.count)
        for (answer, (line, sketch)) in zip(answers, lines) {
            #expect(answer == sketch.commands.map { Self.brackets(Array($0.dropFirst())) + "\n" }.joined(), "\(line)")
        }
    }

    // MARK: variables and expansions

    static let folder = "touch a.txt b.txt a1.jpg b10.jpg '.oculto.txt' 'minhas ferias.txt'; mkdir fotos 'pasta nova'\n"
    static let folderFiles = [".oculto.txt", "a.txt", "a1.jpg", "b.txt", "b10.jpg", "minhas ferias.txt"]
    static let folderFolders = ["fotos", "pasta nova"]

    /// Random lines with everything the expansion engine understands, against bash.
    @Test func anyLineIsExpandedLikeBash() async throws {
        var random = SeededGenerator(seed: 11)
        let variables = ["n": "2", "v": "", "nome": "minhas ferias.txt", "p": "*.txt", "op": "-p  -v", "e": " x ", "q": "a * b", "c": "{1,2}"]
        let pieces = ["a", "b", " ", " ", "$n", "$v", "$nome", "$p", "$op", "$e", "$q", "$c", "${n}", "${op}", "{a,b}", "{1..3}", "{3..1}", "{a..c}", "{1..$n}", "{", "}", ",", "*", "?", "[ab]", "[!a]", "*.txt", ".*", "*/", "\"", "'", "\"$nome\"", "'$n'", "\"*\"", "\\*", "\\$", "\"\"", ".jpg", "$na", "{,x}", "/", "-"]
        var lines: [(String, [String])] = []
        while lines.count < 900 {
            let line = "argv " + (0..<Int.random(in: 1...6, using: &random)).map { _ in pieces.randomElement(using: &random)! }.joined()
            let sketch = ExpansionSketch(line, variables: variables, files: Self.folderFiles, folders: Self.folderFolders)
            guard sketch.problem == nil, !line.hasSuffix("\\"), sketch.argv.first == "argv" else { continue }
            lines.append((line, Array(sketch.argv.dropFirst())))
        }
        let setup = Self.folder + variables.map { "\($0)=\(Self.quoted($1))" }.joined(separator: "\n") + "\n"
        // bash sorts folders in the language's dictionary order; the engine, in code order. The
        // test puts everything in C.
        let output = try await Self.bash("mkdir d; cd d; export LC_ALL=C\n" + setup + Self.argv + lines.map(\.0).joined(separator: "\n"))
        let answers = output.components(separatedBy: "\n").dropLast()
        #expect(answers.count == lines.count)
        for (answer, (line, words)) in zip(answers, lines) { #expect(answer == Self.brackets(words), "\(line)") }
    }

    /// The three lines of the quoting figure, with its values and with others.
    @Test func quotingMatchesBash() async throws {
        let name = QuotingSketch.variable
        for value in QuotingSketch.values + [" x  y ", "?.txt", "[z]", "[A-Z]*", "[[:upper:]]*", "$HOME", "\"a b\"", "it's"] {
            let sketch = QuotingSketch(value: value)
            let calls = QuotingSketch.Way.allCases.map { QuotingSketch.line($0).replacingOccurrences(of: "cat", with: "argv") }
            let output = try await Self.bash("mkdir d; cd d; touch \(QuotingSketch.files.map(Self.quoted).joined(separator: " "))\n" + Self.argv + "\(name)=\(Self.quoted(value))\n" + calls.joined(separator: "\n"))
            #expect(output == QuotingSketch.Way.allCases.map { Self.brackets(sketch.arguments($0)) + "\n" }.joined(), "\(value)")
        }
    }

    @Test(arguments: [false, true])
    func childGetsACopyOfWhatWasExported(_ exported: Bool) async throws {
        let sketch = EnvironmentSketch(exportsName: exported)
        #expect(try await Self.bash(sketch.program) == sketch.parent(4).map(\.value).joined(separator: " ") + "\n")
        // The same program, with the child telling what it has before and after changing.
        let show = "echo \"[$name] [$city]\""
        let output = try await Self.bash(sketch.program.replacingOccurrences(of: "city=Olinda", with: "\(show); city=Olinda; \(show)"))
        let expected = [2, 3].map { step in ["name", "city"].map { name in "[\(sketch.child(step).first { $0.name == name }?.value ?? "")]" }.joined(separator: " ") }
        #expect(output.components(separatedBy: "\n").prefix(2) == expected[...])
    }

    @Test func readKeepsWhatTheFigureKeeps() async throws {
        var random = SeededGenerator(seed: 3)
        let lines = ReadSketch.samples(.pt) + ReadSketch.samples(.en) + (0..<200).map { _ in (0..<Int.random(in: 1...8, using: &random)).map { _ in ["a", "b", " ", " ", "\\"].randomElement(using: &random)! }.joined() + "z" }
        let ways = [(false, false), (true, false), (false, true), (true, true)]
        let output = try await Self.bash(lines.map { line in ways.map { "\(ReadSketch(line, raw: $0.0, keepsEnds: $0.1).command) v <<< \(Self.quoted(line)); echo \"[$v]\"" }.joined(separator: "\n") }.joined(separator: "\n"))
        let expected = lines.flatMap { line in ways.map { "[\(ReadSketch(line, raw: $0.0, keepsEnds: $0.1).value)]" } }
        #expect(output == expected.joined(separator: "\n") + "\n")
    }

    /// What the figure says `echo` receives is what bash and zsh deliver, with anything typed in
    /// the field. Where the two disagree, the figure has to know.
    @Test func globsMatchBashAndZsh() async throws {
        var random = SeededGenerator(seed: 21)
        let atoms = ["a", "b", "1", "2", "j", "x", ".", ".jpg", "*", "*", "?", "[ab]", "[!a]", "[^b]", "[a-c]", "[A-Z]", "[a-Z]", "[!B-c]", "[[:lower:]]", "[[:upper:]a]", "[", "]", "{a,b}", "{1,2}", "{*,.*}", "{", "}", ",", "'*'", "\"?\"", "\\*", "-", " ", "!"]
        var texts = GlobExample.patterns + ["*", "?", "b*", "*1*", "[a-b]?*", "[!b-c]*", "z*", ".*g", ".*", ".?", ".??*", ".[!.]*", "{a,b}1.jpg", "{x,a}1*", "{*,.*}.jpg", "[!]", "[]a]*", "''", "a1.jpg", "*.jpg z*", "*/", "[A-Z]*", "[A-B]1.jpg", "[z-a]*", "[[:upper:]]*", "[![:lower:]]*"]
        texts += (0..<400).map { _ in (0..<Int.random(in: 1...5, using: &random)).map { _ in atoms.randomElement(using: &random)! }.joined() }
        let cases = texts.map { (text: $0, sketch: GlobSketch($0)) }.filter { $0.sketch.unknown == nil }
        #expect(cases.count > 300)

        let files = GlobExample.files.joined(separator: " ")
        let lines = cases.map { "argv \($0.text)" }.joined(separator: "\n")
        let bash = try await Self.bash("mkdir d; cd d; touch \(files)\n" + Self.argv + lines).components(separatedBy: "\n")
        for (answer, item) in zip(bash, cases) { #expect(answer == Self.brackets(item.sketch.argv), "bash: \(item.text)") }

        // In zsh each line runs separately: a pattern that matches nothing fails the line. Loose
        // braces and lists have a different grammar there.
        let same = cases.filter { $0.text.replacing(/\{[^{}]+,[^{}]+\}/, with: "").wholeMatch(of: /[a-z0-9.*?' ]*/) != nil }
        #expect(same.count > 60)
        let zsh = try await Self.bash("mkdir d; cd d; touch \(files)\ncat > ../z <<'FIM'\n" + Self.argv + same.map { "(argv \($0.text)) 2>/dev/null || echo ERRO" }.joined(separator: "\n") + "\nFIM\n/bin/zsh -f ../z").components(separatedBy: "\n")
        for (answer, item) in zip(zsh, same) {
            if item.sketch.hasLeftover { #expect(answer == "ERRO", "zsh: \(item.text)") }
            else if !item.sketch.zshDiffers { #expect(answer == Self.brackets(item.sketch.argv), "zsh: \(item.text)") }
        }
    }

    /// The range follows the language's order: `[A-Z]` catches `b`, and not `a`. The rule comes
    /// from bash, character by character.
    @Test func rangesFollowTheOrderOfBash() async throws {
        var random = SeededGenerator(seed: 33)
        let ascii = (33..<127).map { Character(UnicodeScalar($0)) }, letters = ascii.filter(\.isLetter)
        // What has a function inside brackets is left out of the endpoints.
        let edges = ascii.filter { !"[]\\-!^:.='".contains($0) } + ["é", "Ç"]
        var lists = ["A-Z", "a-z", "a-Z", "z-A", "Z-a", "b-B", "B-b", "0-9", "9-a", "!A-Z", "^a-c", "a-cX-Z", "z-ab", "a-", "-a", "[:upper:]", "[:lower:]0-9", "![:punct:]"]
        lists += (0..<120).map { _ in "\(edges.randomElement(using: &random)!)-\(edges.randomElement(using: &random)!)" }
        lists += (0..<120).map { _ in "\(letters.randomElement(using: &random)!)-\(letters.randomElement(using: &random)!)" }
        let subjects = ascii.map(String.init) + ["á", "É", "ç", "Ñ"]
        let code = "all=(\(subjects.map(Self.quoted).joined(separator: " ")))\nwhile IFS= read -r p; do\n  o=\n  for c in \"${all[@]}\"; do case $c in $p) o=$o$c ;; esac; done\n  printf '%s\\n' \"$o\"\ndone <<'FIM'\n" + lists.map { "[\($0)]\n" }.joined() + "FIM"
        let answers = try await Self.bash(code).components(separatedBy: "\n").dropLast()
        #expect(answers.count == lists.count)
        for (list, answer) in zip(lists, answers) {
            let glob = GlobPattern("[\(list)]")
            #expect(subjects.filter { glob.matches($0) }.joined() == answer, "[\(list)]")
        }
    }

    @Test func globFigureOwnsUpToWhatItCannotRead() {
        for (text, char) in [("$x", "$"), ("*\\", "\\"), ("a;b", ";"), ("'*", "'"), ("`ls`", "`"), ("~", "~")] as [(String, Character)] {
            let sketch = GlobSketch(text)
            #expect(sketch.unknown == char, "\(text)")
            #expect(sketch.argv.isEmpty)
        }
        #expect(GlobSketch("{a,b}1.jpg").argv == ["a1.jpg", "b1.jpg"])
        #expect(GlobSketch("{a,b}1.jpg").hasBraces)
        #expect(GlobSketch(".*").hasDots)
        #expect(GlobSketch("[A-Z]*").argv == ["b1.jpg", "b10.jpg", "c1.png"])
        #expect(GlobSketch("[A-Z]*").byDictionary == ["b1.jpg", "b10.jpg", "c1.png"])
        #expect(GlobSketch("[ab]*").byDictionary.isEmpty)
    }

    @Test func orderMatchesBash() async throws {
        for line in OrderExample.lines {
            let words = line.split(separator: " ", maxSplits: 1)
            let setup = OrderExample.variables.map { "\($0.name)=\(Self.quoted($0.value))" }.joined(separator: "\n")
            let output = try await Self.bash("mkdir d; cd d; touch \(OrderExample.files.joined(separator: " ")); mkdir \(Self.quoted(OrderExample.folder))\n\(setup)\n" + Self.argv + "argv \(words[1])")
            #expect(output == Self.brackets(Array(OrderExample.sketch(line).argv.dropFirst())) + "\n", "\(line)")
        }
    }

    @Test func anyCutFallsLikeBash() async throws {
        var random = SeededGenerator(seed: 5)
        let values = ["backup.2026.tar.gz", "relatorios/2026/vendas.final.csv", "semponto", ".oculto", "a.b", ""]
        let patterns = ["*.", ".*", "*/", "/*", "*", "?", "r*s", "*[0-9]", "[a-m]*", "[A-S]*", "*[Q-Z]", "[[:alpha:]]*.", "**", "b*k", "*.*", "."]
        var cases: [(String, TrimSketch.Operator, String)] = []
        for value in values { for op in TrimSketch.Operator.allCases { for pattern in patterns { cases.append((value, op, pattern)) } } }
        cases.shuffle(using: &random)
        let output = try await Self.bash(cases.map { "v=\(Self.quoted($0.0)); echo \"[${v\($0.1.rawValue)\($0.2)}]\"" }.joined(separator: "\n"))
        for (answer, (value, op, pattern)) in zip(output.components(separatedBy: "\n"), cases) {
            #expect(answer == "[\(TrimSketch(value, op, pattern).result)]", "\(value) \(op.rawValue)\(pattern)")
        }
    }

    // MARK: redirection

    @Test(arguments: DescriptorSketch.Order.allCases)
    func descriptorsMatchBash(_ order: DescriptorSketch.Order) async throws {
        let sketch = DescriptorSketch(order), names = DescriptorSketch.names, end = sketch.states[4]
        // The screen is the caller's output, both together, as in Terminal.
        let output = try await Self.bash("touch \(names.here); { \(DescriptorSketch.command(order)); } 2>&1; echo '--'; cat \(names.output)")
        #expect(output == end.screen + "--\n" + String(decoding: end.file ?? [], as: UTF8.self))
        if order == .twice { #expect(end.lost == DescriptorSketch.list.utf8.count) }
    }

    @Test(arguments: PipeSketch.Scenario.allCases)
    func pipesEndLikeTheFigure(_ scenario: PipeSketch.Scenario) async throws {
        let sketch = PipeSketch(scenario)
        let output = try await Self.bash("\(sketch.pipeline)\necho \"${PIPESTATUS[*]}\"\n\(sketch.commands.writer) | wc -c")
        let words = output.split(whereSeparator: \.isWhitespace).map(String.init)
        #expect(words == [sketch.states.last!.output].filter { !$0.isEmpty } + sketch.status.split(separator: " ").map(String.init) + [words.last!])
        // The figure's blocks are the real size, rounded up.
        #expect((Int(words.last!)! + PipeSketch.blockBytes - 1) / PipeSketch.blockBytes == sketch.total)
        #expect(sketch.states.allSatisfy { (0...PipeSketch.capacity).contains($0.inside) && $0.written <= sketch.total })
    }

    // MARK: arguments, conditionals, loops, functions and arrays

    @Test(arguments: AppLanguage.allCases, [false, true])
    func argumentFormsMatchBash(_ language: AppLanguage, _ comma: Bool) async throws {
        for args in StarSketch.samples(language) {
            let sketch = StarSketch(args: args, files: StarSketch.files, comma: comma)
            // Only the figure's two files in the folder.
            let code = Self.argv + "mkdir p && cd p && touch \(StarSketch.files.joined(separator: " "))\nset -- \(args.map(Self.quoted).joined(separator: " "))\n\(comma ? "IFS=,\n" : "")"
                + StarSketch.Form.allCases.map { "argv \($0.rawValue)" }.joined(separator: "\n")
            #expect(try await Self.bash(code) == StarSketch.Form.allCases.map { Self.brackets(sketch.result($0)) + "\n" }.joined(), "\(args)")
        }
    }

    @Test func optionLoopMatchesBash() async throws {
        for args in OptionsSketch.samples {
            let sketch = OptionsSketch(args), end = try #require(sketch.states.last)
            let script = OptionsSketch.program + "\necho \"$lines $verbose $#\"\n"
            let output = try await Self.bash("bash s.sh \(args.map(Self.quoted).joined(separator: " ")); echo \"$?\"", files: ["s.sh": script])
            #expect(output == (sketch.failed ? "2\n" : "\(end.lines) \(end.detail) \(args.count - end.consumed)\n0\n"), "\(args)")
        }
    }

    @Test(arguments: AppLanguage.allCases, BracketSketch.Form.allCases)
    func bracketsAnswerLikeBash(_ language: AppLanguage, _ form: BracketSketch.Form) async throws {
        for value in BracketSketch.values(language) {
            let sketch = BracketSketch(form, value, language)
            let output = try await Self.bash("mkdir p && cd p && touch \(BracketSketch.files.joined(separator: " "))\nr=\(Self.quoted(value))\n{ \(form.code(language)); } 2> ../queixa.txt\necho \"$?\"\ncat ../queixa.txt")
            #expect(output.hasPrefix("\(sketch.status)\n"), "\(value)")
            #expect(sketch.complaint.map { output.contains($0) } ?? (output == "\(sketch.status)\n"), "\(value): \(output)")
        }
    }

    @Test(arguments: [false, true], [false, true])
    func chainsRunLikeTheFigure(_ a: Bool, _ b: Bool) async throws {
        let sketch = ChainSketch(a: a, b: b)
        let output = try await Self.bash("""
        A() { printf A; \(a); }; B() { printf B; \(b); }; C() { printf C; }
        A && B || C; echo " $?"
        if A; then B; else C; fi; echo " $?"
        """)
        let names = { (ran: [Bool]) in zip(["A", "B", "C"], ran).filter(\.1).map(\.0).joined() }
        #expect(output == "\(names(sketch.chain)) \(sketch.chainStatus)\n\(names(sketch.branch)) \(sketch.branchStatus)\n")
    }

    @Test(arguments: AppLanguage.allCases, CursorSketch.Scenario.allCases)
    func readLoopsPassLikeTheFigure(_ language: AppLanguage, _ scenario: CursorSketch.Scenario) async throws {
        let sketch = CursorSketch(scenario, language), end = try #require(sketch.states.last)
        let code = sketch.code.replacingOccurrences(of: "do\n", with: "do\n  passes=$((passes + 1))\n")
        let output = try await Self.bash("passes=0\n{ \(code)\n} > /dev/null\necho \"$passes [$line]\"", files: ["list.txt": sketch.text])
        #expect(output == "\(end.passes) [\(end.line ?? "")]\n")
    }

    @Test(arguments: AppLanguage.allCases)
    func southAddsUpLikeTheFigure(_ language: AppLanguage) async throws {
        let file = "sales.csv", data = try #require(courses[language]?.dataFiles[file])
        let rows = try await Self.bash("grep ,\(language.t("South", "Sul")), \(file) | cut -d, -f4", files: [file: data])
        #expect(rows.split(separator: "\n").compactMap { Int($0) } == PipeSumSketch.amounts)
    }

    @Test(arguments: [false, true])
    func framesFindTheVariableBashFinds(_ local: Bool) async throws {
        let sketch = FramesSketch(local: local), end = try #require(sketch.states.last)
        #expect(try await Self.bash(sketch.program) == end.output + "\n")
    }

    @Test(arguments: AppLanguage.allCases, [false, true])
    func functionOutputsGoWhereTheFigureShows(_ language: AppLanguage, _ toErrors: Bool) async throws {
        let sketch = OutputsSketch(toErrors: toErrors, lang: language)
        let output = try await Self.bash("{ \(sketch.program)\n} 2> tela.txt\necho \"$\(sketch.variable)\"\necho --\ncat tela.txt")
        #expect(output == sketch.captured.map { $0 + "\n" }.joined() + "--\n" + sketch.screen.map { $0 + "\n" }.joined())
    }

    @Test func arrayCellsMatchBash() async throws {
        let sketch = ArraySketch("queue")
        let show = #"echo "${#queue[@]}|${!queue[*]}|${queue[${#queue[@]}-1]}|${queue[@]: -1}""#
        let output = try await Self.bash(sketch.states.map { $0.command + "\n" + show }.joined(separator: "\n"))
        #expect(output == sketch.states.map { "\($0.count)|\($0.indexes)|\($0.byLength)|\($0.last)\n" }.joined())
    }

    // MARK: robustness

    @Test(arguments: AppLanguage.allCases, [false, true])
    func errexitStopsWhereTheFigureSays(_ language: AppLanguage, _ pipefail: Bool) async throws {
        for item in ErrexitCase.all(language) {
            let script = "set -e\(pipefail ? " -o pipefail" : "")\n\(item.code)\necho CHEGOU\n"
            let output = try await Self.bash("bash s.sh 2> /dev/null | tail -n 1", files: ["s.sh": script])
            #expect((output != "CHEGOU\n") == item.stops(pipefail: pipefail), "\(item.code)")
        }
    }

    /// An outside reader looks at the file at each step, while `generate` writes slowly.
    @Test(arguments: [false, true], [false, true])
    func readersSeeWhatTheFigureShows(_ safe: Bool, _ fails: Bool) async throws {
        let (old, new) = RenameSketch.versions, sketch = RenameSketch(safe: safe, fails: fails)
        let script = """
        set -e
        ver() { { cat server.conf; echo --; } >> visto.txt; }
        generate() { ver; echo '\(new[0])'; ver; \(fails ? "return 1" : "echo '\(new[1])'")\(safe && !fails ? "; ver" : ""); }
        ver
        \(RenameSketch.code(safe: safe))
        """
        let output = try await Self.bash("bash s.sh; cat server.conf >> visto.txt; echo -- >> visto.txt; ls server.conf*; cat visto.txt", files: ["s.sh": script, "server.conf": old.map { $0 + "\n" }.joined()])
        #expect(output == "server.conf\n" + sketch.states.map { $0.target.map { $0 + "\n" }.joined() + "--\n" }.joined())
    }

    // MARK: processes

    @Test(arguments: ForkCase.allCases)
    func forksEndLikeTheFigure(_ choice: ForkCase) async throws {
        let code = switch choice {
        case .killed: "sleep 60 & kill -9 $!; wait $!"
        case .forbidden: "echo 'echo oi' > x.sh; ./x.sh"
        default: choice.command
        }
        let output = try await Self.bash("{ \(code); } > /dev/null 2>&1; echo \"$?\"")
        #expect(output == (choice.status.map { "\($0)\n" } ?? ""))
        #expect(choice.notes(.pt).count == choice.timeline(.pt).stops.count)
    }

    @Test(arguments: SubshellForm.allCases)
    func subshellsKeepWhatTheFigureKeeps(_ form: SubshellForm) async throws {
        let inside = "echo \"$x|$city\"; x=2; cd /"
        let output = try await Self.bash("""
        base=$PWD; x=1; export city=Recife
        \(form.code(inside))
        [ "$PWD" = "$base" ] && pasta=/tmp || pasta=$PWD
        echo "$x|$pasta|$city"
        """, files: ["s.sh": inside])
        #expect(output == "\(form.born.x)|\(form.born.city)\n\(form.after.x)|\(form.after.folder)|\(form.after.city)\n")
    }

    @Test(arguments: [(false, false), (true, false), (true, true)])
    func waitsCountLikeTheFigure(_ mode: (parallel: Bool, each: Bool)) async throws {
        let sketch = BackgroundSketch(parallel: mode.parallel, each: mode.each)
        let output = try await Self.bash("""
        task() { echo "$1" >> ordem.txt; sleep 0.2; [ "$1" -ne 2 ]; }
        failed=0
        \(sketch.code)
        echo "$failed"
        """)
        #expect(output == "\(sketch.failures)\n")
    }

    /// The script runs in a group of its own, as in the Terminal foreground, and the signal arrives
    /// during the `sleep`.
    @Test(arguments: TrapCase.allCases)
    func trapsRunLikeTheFigure(_ choice: TrapCase) async throws {
        let output = try await Self.bash("""
        set -m
        bash s.sh > saida.txt 2>&1 &
        script=$!
        until [ -e pronto.txt ]; do sleep 0.05; done
        sleep 0.2
        kill -s \(choice.signal) -- \(choice.hitsEveryone ? "-" : "")$script
        wait $script 2> /dev/null
        echo "$?"
        [ -e tmp.txt ] && echo ficou || echo apagado
        pgrep -g $script > /dev/null && echo orfao || echo ninguem
        grep -c fim saida.txt
        kill -9 -- -$script 2> /dev/null
        true
        """, files: ["s.sh": "tmp=tmp.txt\ntouch tmp.txt pronto.txt\n\(choice.code.joined(separator: "\n"))\necho fim\n"])
        let orphan = choice.timeline(.pt).bars.contains { $0.kind == .orphan }
        #expect(output == "\(choice.status)\n\(choice.cleans ? "apagado" : "ficou")\n\(orphan ? "orfao" : "ninguem")\n\(choice == .swallowed ? 1 : 0)\n")
    }

    /// The same keys, in a real terminal.
    @Test(arguments: [[JobSession.Action.ctrlZ, .bg, .ctrlC, .fg, .ctrlC], [.ctrlZ, .kill], [.ctrlZ, .bg, .kill], [.ctrlZ, .fg, .ctrlC]])
    func jobsTalkLikeBash(_ actions: [JobSession.Action]) async throws {
        var session = JobSession(), keys = "printf 'sleep 60\\n'; sleep 0.6\n"
        for action in actions {
            let front = session.state == .front
            session.apply(action)
            let typed = switch action {
            case .ctrlZ: "\\032"
            case .ctrlC: front ? "\\003' ; sleep 0.4; printf 'echo $?\\n" : "\\003"
            case .kill: "kill %%1\\n' ; sleep 0.4; printf '\\n"
            default: "\(action.rawValue)\\n"
            }
            keys += "printf '\(typed)'; sleep 0.4\n"
        }
        let output = try await Self.bash("{ sleep 0.6\n\(keys)printf 'exit\\n'; sleep 0.2; } | PS1='$ ' script -q /dev/null bash --noprofile --norc -i")
        let clean = { (lines: [String]) in lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty && $0 != "$" } }
        let lines = output.replacingOccurrences(of: "\r", with: "").components(separatedBy: "\n")
        let start = try #require(lines.lastIndex(of: "$ sleep 60")), end = try #require(lines.lastIndex { $0.hasPrefix("$ exit") })
        #expect(clean(Array(lines[start..<end])) == clean(session.lines))
    }

    @Test(arguments: CommandLookup.Name.allCases)
    func lookupMatchesType(_ name: CommandLookup.Name) async throws {
        for shadowed in [false, true] {
            for executable in [false, true] {
                let lookup = CommandLookup(name, shadowed: shadowed, executable: executable)
                let output = try await Self.bash("""
                    \(shadowed ? "ls() { :; }" : "")
                    printf '#!/bin/bash\\n' > greeting.sh
                    \(executable ? "chmod +x greeting.sh" : "")
                    \(name.rawValue) > /dev/null 2>&1 < /dev/null
                    s=$?
                    [ \(name == .awk ? 1 : 0) -eq 1 ] && s=0
                    printf '%s %s %s' "$(type -t \(name.rawValue))" "$s" "$(type -P \(name.rawValue))"
                    """)
                let found: String = if lookup.kind == "file", case .folder(let folder)? = lookup.visited.last { "\(folder)/\(name.rawValue)" } else if lookup.kind == "file" { name.rawValue } else { "" }
                // `type -P` finds the file even when something else holds the name ahead of it.
                #expect(output.hasPrefix("\(lookup.kind) \(lookup.status) "), "\(name.rawValue): \(output)")
                if lookup.kind == "file" { #expect(output.hasSuffix(" " + found), "\(name.rawValue): \(output)") }
            }
        }
    }

    @Test func pathIsTheCoursePath() async throws {
        #expect(try await Self.bash("echo \"$PATH\"") == CommandLookup.path.joined(separator: ":") + "\n")
    }

    @Test func permissionsMatchTheSystem() async throws {
        let modes = [0o644, 0o744, 0o755, 0o111, 0o555, 0o200, 0o444, 0o100, 0o500, 0o311, 0o600, 0o000, 0o077]
        for octal in modes {
            let mode = FileMode(octal: octal)
            let output = try await Self.bash("""
                printf '#!/bin/bash\\n:\\n' > s.sh
                chmod \(mode.octal) s.sh
                ls -l s.sh | cut -c1-10
                for c in './s.sh' 'bash s.sh' 'cat s.sh' 'echo >> s.sh'; do eval "$c" > /dev/null 2>&1; echo "$?"; done
                """)
            let expected = ([mode.listing] + FileMode.Action.allCases.map { String(mode.status($0)) }).joined(separator: "\n") + "\n"
            #expect(output == expected, "\(mode.octal)")
        }
    }
}

/// The same draw on every run, so that a failure repeats.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
