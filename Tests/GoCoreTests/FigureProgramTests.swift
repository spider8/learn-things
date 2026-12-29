import CodeCore
import Foundation
@testable import GoCore
import LearnCore
import Testing

/// O que as figuras mostram é o que o Go faz: os programas delas rodam, e os modelos batem com ele.
@Suite(.serialized) struct FigureProgramTests {
    /// A saída de um trecho, com os imports que o app acrescenta.
    static func run(_ code: String) async throws -> RunOutcome {
        let example = GoLanguage().example(info: "go", body: code)
        return await GoRunner(toolchain: toolchain!, language: .pt).run(example: example, course: course)
    }

    static func output(_ code: String) async throws -> String {
        let outcome = try await run(code)
        let process = try #require(outcome.process, "não compilou: \(outcome.errors.map(\.message))\n\(code)")
        #expect(process.status == 0, "\(process.stderr)\n\(code)")
        return process.stdout.trimmingCharacters(in: .newlines)
    }

    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func everyProgramPrintsWhatTheFigureSays(_ language: AppLanguage) async throws {
        for program in CheckedPrograms.all(language) {
            let outcome = try await Self.run(program.source)
            if let process = outcome.process {
                #expect(process.stdout.trimmingCharacters(in: .newlines) == program.output, "\(program.source)")
                if let failure = program.failure {
                    #expect(outcome.panic?.message.contains(failure) == true, "\(program.source)\n\(process.stderr)")
                } else {
                    #expect(process.status == 0, "\(program.source)\n\(process.stderr)")
                }
            } else {
                let failure = try #require(program.failure, "não compilou: \(outcome.errors.map(\.message))\n\(program.source)")
                #expect(outcome.errors.first?.message.contains(failure) == true, "\(outcome.errors.map(\.message))\n\(program.source)")
            }
        }
    }

    // MARK: Pontos e vírgulas

    /// As linhas em que o analisador do próprio Go põe um ponto e vírgula.
    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func semicolonsGoWhereTheScannerPutsThem(_ language: AppLanguage) async throws {
        var codes = SemicolonSketch.allCases.flatMap { [$0.program(fixed: false, language).code, $0.program(fixed: true, language).code] }
        codes.append("x++\nreturn\nbreak\nfor\nx +\na[0]\n'a'\n1.5\nfunc\ncontinue\nx,\nfallthrough\nreturn x\n{\n(\n--")
        // O Swift escreve `\'`, que o Go não aceita entre aspas duplas.
        let list = codes.map { String(reflecting: $0 + "\n").replacingOccurrences(of: "\\'", with: "'") }.joined(separator: ", ")
        let text = try await Self.output("""
        package main

        import (
            "fmt"
            "go/scanner"
            "go/token"
        )

        func main() {
            for _, code := range []string{\(list)} {
                var s scanner.Scanner
                files := token.NewFileSet()
                file := files.AddFile("", files.Base(), len(code))
                s.Init(file, []byte(code), nil, 0)
                for {
                    pos, tok, lit := s.Scan()
                    if tok == token.EOF {
                        break
                    }
                    if tok == token.SEMICOLON && lit == "\\n" {
                        fmt.Print(file.Line(pos), " ")
                    }
                }
                fmt.Print("|")
            }
        }
        """)
        let expected = codes.map { code in
            SemicolonSketch.triggers(in: code).enumerated().filter { $0.element != nil }.map { "\($0.offset + 1) " }.joined() + "|"
        }.joined()
        #expect(text == expected)
    }

    // MARK: Números

    @Test(.enabled(if: toolchain != nil))
    func bytesWrapLikeGo() async throws {
        let text = try await Self.output("""
        for i := range 256 {
            for _, d := range []int{-10, -1, 1, 10} {
                u, s := uint8(i), int8(i)
                u += uint8(d)
                s += int8(d)
                fmt.Print(u, " ", s, " ")
            }
        }
        """)
        var expected: [Int] = []
        for i in 0..<256 {
            for d in [-10, -1, 1, 10] {
                for signed in [false, true] {
                    var byte = WrappingByte(i, signed: signed)
                    let before = byte.value
                    byte.add(d)
                    expected.append(byte.value)
                    #expect((byte.event == .none) == byte.range.contains(before + d))
                    #expect(zip(byte.weights, byte.digits).filter(\.1).map(\.0).reduce(0, +) == byte.value)
                }
            }
        }
        #expect(text.split(separator: " ").compactMap { Int($0) } == expected)
    }

    // MARK: Texto

    @Test(.enabled(if: toolchain != nil))
    func runesAreEncodedLikeGo() async throws {
        let texts = ["Go", "pão", "née", "🐹", "👨‍👩‍👧", "e\u{301}", "\u{7F}\u{80}\u{7FF}\u{800}\u{FFFF}\u{10000}"]
        let list = texts.map { text in "\"" + text.unicodeScalars.map { String(format: "\\U%08x", $0.value) }.joined() + "\"" }.joined(separator: ", ")
        let text = try await Self.output("""
        for _, s := range []string{\(list)} {
            for i, r := range s {
                fmt.Printf("%d %U %d", i, r, r)
                for _, b := range []byte(string(r)) {
                    fmt.Printf(" %08b", b)
                }
                fmt.Print("|")
            }
        }
        """)
        let expected = texts.map { text in
            RuneSketch.runes(of: text).map { rune in
                "\(rune.offset) \(rune.name) \(rune.number) " + rune.bytes.map { $0.prefix + $0.payload }.joined(separator: " ") + "|"
            }.joined()
        }.joined()
        #expect(text == expected)
        for rune in texts.flatMap(RuneSketch.runes) {
            #expect(Int(rune.bytes.map(\.payload).joined(), radix: 2) == rune.number)
        }
    }

    @Test(.enabled(if: toolchain != nil))
    func verbsFormatLikeGo() async throws {
        var sketches: [VerbSketch] = []
        for value in VerbSketch.Value.allCases {
            for left in [false, true] {
                for zeros in [false, true] {
                    for width in 0...10 {
                        for precision in [nil, 0, 1, 2, 3, 4] {
                            sketches.append(VerbSketch(value: value, left: left, zeros: zeros, width: width, precision: precision))
                        }
                    }
                }
            }
        }
        let calls = sketches.map { "fmt.Printf(\"\($0.verb)|\", \($0.value.literal))" }.joined(separator: "\n")
        let text = try await Self.output(calls)
        #expect(text == sketches.map { $0.result + "|" }.joined())
        #expect(sketches.allSatisfy { $0.value != .integer || !$0.verb.contains(".") })
        // Escolhidas num decimal, as casas voltam depois de passar pelo inteiro.
        var sketch = VerbSketch(value: .decimal, zeros: true, precision: 2)
        sketch.value = .integer
        #expect(sketch.result == "00012345")
        sketch.value = .decimal
        #expect(sketch.result == "00004.50")
    }

    /// Os contadores são os do Go para o texto inteiro, por mais longo que seja; o desenho é que para.
    @Test(.enabled(if: toolchain != nil))
    func aTypedTextIsCountedWhole() async throws {
        let texts = ["", "a", "pão", "programação", "jalapeño purée", "12345678", "123456789", "não há ação sem reação, né?",
                     "👨‍👩‍👧👍🏽🇧🇷 família", "e\u{301}e\u{301}e\u{301}e\u{301}e\u{301}e\u{301}e\u{301}e\u{301}e\u{301}", "日本語のとても長い文章です", "مرحبا بالعالم",
                     String(repeating: "ção ", count: 200), String(repeating: "🐹", count: 50)]
        let list = texts.map { text in "\"" + text.unicodeScalars.map { String(format: "\\U%08x", $0.value) }.joined() + "\"" }.joined(separator: ", ")
        let text = try await Self.output("for _, s := range []string{\(list)} {\n\tfmt.Print(len(s), \" \", utf8.RuneCountInString(s), \"|\")\n}")
        #expect(text == texts.map { "\(TypedText($0).byteCount) \(TypedText($0).runeCount)|" }.joined())
        for typed in texts.map(TypedText.init) {
            #expect(typed.shown.count + typed.hidden == typed.letterCount && typed.shown.count <= TypedText.drawn)
            #expect(typed.text.hasPrefix(typed.shown.map(\.text).joined()))
        }
    }

    /// A linha pintada no programa é a que o compilador acusa.
    @Test(.enabled(if: toolchain != nil), arguments: BuildPipeline.allCases)
    func theBuildStopsAtThePaintedLine(_ build: BuildPipeline) async {
        let outcome = await GoRunner(toolchain: toolchain!, language: .pt).run(build.program(.pt).code)
        #expect(outcome.errors.first?.line == build.line, "\(outcome.errors.map(\.message))")
    }

    @Test(.enabled(if: toolchain != nil))
    func builderGrowsLikeGo() async throws {
        let text = try await Self.output("""
        var b strings.Builder
        last := 0
        for i := range 1000 {
            b.WriteByte('a')
            if b.Cap() != last {
                fmt.Print(i, " ", b.Cap(), " ")
                last = b.Cap()
            }
        }
        """)
        #expect(text.split(separator: " ").compactMap { Int($0) } == ConcatCost(rounds: 1000).growths.flatMap { [$0.copied, $0.capacity] })
    }

    // MARK: Laços

    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func theOldLoopVariableIsShared(_ language: AppLanguage) async throws {
        let text = try await Self.output(LoopVariable.oldSource(language))
        #expect(text == LoopVariable.old(language).output)
    }

    @Test func theLoopWalkPrintsWhatTheProgramDoes() {
        #expect(LoopWalk().steps.last?.printed == LoopWalk.program.output)
        #expect(LoopWalk().steps.last?.i == 4)
    }

    // MARK: Structs

    @Test(.enabled(if: toolchain != nil))
    func paddingIsTheCompilers() async throws {
        func orders(_ rest: [PaddingSketch.Field]) -> [[PaddingSketch.Field]] {
            rest.isEmpty ? [[]] : rest.flatMap { first in orders(rest.filter { $0 != first }).map { [first] + $0 } }
        }
        let sketches = orders(PaddingSketch.Field.allCases).map(PaddingSketch.init)
        #expect(sketches.count == 24)
        let text = try await Self.output("var base int\n_ = base\n" + sketches.map { sketch in
            let fields = sketch.order.map { "\($0.name(.en)) \($0.type)" }.joined(separator: "; ")
            let offsets = sketch.order.map { "unsafe.Offsetof(v.\($0.name(.en)))" }.joined(separator: ", ")
            return "{ var v struct{ \(fields) }; fmt.Print(unsafe.Sizeof(v), \" \", \(offsets.replacingOccurrences(of: ", ", with: ", \" \", ")), \" \") }"
        }.joined(separator: "\n"))
        #expect(text.split(separator: " ").compactMap { Int($0) } == sketches.flatMap { [$0.size] + $0.slots.map(\.offset) })
        for sketch in sketches {
            #expect(sketch.gaps.map(\.count).reduce(0, +) == sketch.size - sketch.used)
        }
    }

    // MARK: Slices

    @Test(.enabled(if: toolchain != nil), arguments: [0, 3])
    func slicesGrowLikeTheRuntime(from capacity: Int) async throws {
        let start = capacity == 0 ? "var s []int" : "s := make([]int, 0, \(capacity))"
        let text = try await Self.output("""
        \(start)
        for i := range 5000 {
            s = append(s, i)
            fmt.Print(cap(s), " ")
        }
        """)
        var slice = GrowingSlice(capacity: capacity)
        let expected = (0..<5000).map { _ in
            slice.append()
            return slice.capacity
        }
        #expect(text.split(separator: " ").compactMap { Int($0) } == expected)
    }

    @Test(.enabled(if: toolchain != nil))
    func windowsShowWhatTheySay() async throws {
        let text = try await Self.output("""
        try := func(s []byte, n int) {
            defer func() {
                if r := recover(); r != nil {
                    fmt.Println(strings.TrimPrefix(fmt.Sprint(r), "runtime error: slice bounds out of range "))
                }
            }()
            fmt.Println(string(s[:n]))
        }
        letters := []byte("abcdefgh")
        for i := 0; i <= 8; i++ {
            for j := i; j <= 8; j++ {
                for k := j; k <= 9; k++ {
                    s := letters[i:j]
                    if k < 9 {
                        s = letters[i:j:k]
                    }
                    for n := 0; n <= 8; n++ {
                        fmt.Print(len(s), " ", cap(s), " ", string(s), " ")
                        try(s, n)
                    }
                }
            }
        }
        """)
        var expected: [String] = []
        for i in 0...8 { for j in i...8 { for k in j...9 { for n in 0...8 {
            let window = SliceWindow(start: i, end: j, limit: k < 9 ? k : nil, again: n)
            let again = switch window.reslice {
            case .success(let text): text
            case .failure(let panic): String(panic.message.trimmingPrefix("slice bounds out of range "))
            }
            expected.append("\(window.length) \(window.capacity) \(window.text) \(again)")
        } } } }
        #expect(text.components(separatedBy: "\n") == expected)
    }
}
