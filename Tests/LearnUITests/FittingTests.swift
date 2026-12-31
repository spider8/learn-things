import AppKit
import LearnCore
import SwiftUI
import Testing
@testable import LearnUI

/// What fits on one line: the path in the toolbar and short code in running text.
struct FittingTests {
    @Test func theCounterLeavesBeforeTheSectionAndTheTitleStaysWhole() {
        func fit(_ limit: CGFloat) -> PathFit { PathFit(sections: ["Capítulo 9"], title: "Canais e select", counter: "9 de 13", limit: limit) }
        #expect(fit(600) == .whole)
        #expect(fit(80) == .titleOnly)
        let order = stride(from: 600, through: 80, by: -2).map { fit(CGFloat($0)) }
        var steps: [PathFit] = []
        for step in order where steps.last != step { steps.append(step) }
        #expect(steps == [.whole, .withoutCounter, .titleOnly])
    }

    @Test @MainActor func shortCodeWithAnOperatorDoesNotBreak() {
        #expect(MarkdownText.joined("a / 24") == "a\u{00A0}/\u{00A0}24")
        #expect(MarkdownText.joined("(x, y)") == "(x,\u{00A0}y)")
        func glued(_ code: String) -> String { LineGlue.code(code).replacingOccurrences(of: "\u{2060}", with: "·").replacingOccurrences(of: "\u{00A0}", with: "_") }
        #expect(glued("${nome##*.}") == "$·{nome#·#·*·.}")
        #expect(glued("\"${!a[@]}\"") == "\"$·{!·a[@]}\"")
        #expect(glued("$( )") == "$·(_)" && glued("$(( ))") == "$·((_))" && glued("[[ ]]") == "[[_]]" && glued("f() { }") == "f() {_}")
        #expect(glued("vec![1]") == "vec!·[1]")
        // In a command, spaces still break, and only they do.
        #expect(glued("local n=$(wc -l notas.txt)") == "local n=·$·(wc -·l notas.txt)")
        #expect(glued("awk '{ n[$1]++ }'") == "awk '{ n[$·1]·+·+ }'")
        for path in ["fotos/natal", "Content-Length", "image/png"] {
            #expect(glued(path) == path, "a path and a compound word read well when split")
        }
        #expect(glued("go run main.go") == "go run main.go", "where macOS does not break, no glue goes in")
        #expect(glued("./servidor") == ".·/·servidor" && glued("rwxr-xr-x") == "rwxr-xr-x")
        let long = "${variavel_de_nome_comprido:-valor}"
        #expect(glued(long) == long.replacingOccurrences(of: "${", with: "$·{"), "o longo quebra onde der")
        #expect("e \"${!a[@]}\", com $( ) ou $1".keepingExpressionsWhole == "e \"$\u{2060}{!\u{2060}a[@]}\", com $\u{2060}(\u{00A0}) ou $1")
        #expect(MarkdownText.joined("go run main.go") == "go run main.go", "between words the break does no harm")
        #expect(MarkdownText.joined("let total = prices.iter().sum()") == "let total = prices.iter().sum()", "o longo quebra onde der")
        func text(_ markdown: String, joinsCode: Bool = true) -> String { String(MarkdownText.attributed(markdown, size: 13, joinsCode: joinsCode).characters) }
        #expect(text("divide `a / 24` e **soma** `b + 1`") == "divide a\u{00A0}/\u{2060}\u{00A0}24 e soma b\u{00A0}+\u{2060}\u{00A0}1")
        #expect(!text("`a / 24`", joinsCode: false).contains("\u{00A0}"))
        // A network prefix stays whole on the line; a fraction and a path outside code stay as they are.
        #expect(text("a /16 e a **/24**, 1/2 e /etc") == "a /\u{2060}16 e a /\u{2060}24, 1/2 e /etc")
    }

    /// The searched word is found with the glue in the middle of it, and the highlight covers the
    /// whole expression.
    @Test @MainActor func theSearchSeesThroughTheGlue() throws {
        let text = MarkdownText.attributed("soma com `$(( ))` e `${nome%.*}` no fim", size: 13, joinsCode: false)
        for term in ["nome", "fim"] {
            let marked = text.highlighting([term]).runs.filter { $0.backgroundColor == Theme.searchMark }.map { String(text[$0.range].characters) }
            #expect(marked == [term])
        }
    }

    /// All the inline code in the courses' text, in macOS's line breaker: at no width where the
    /// piece fits does it split, apart from spaces and, in a path or compound word, the slash and
    /// the hyphen.
    @Test(arguments: ["shell", "go", "rust", "tcp", "browser", "editor", "database"])
    func aCodeHasNoOtherPlaceToBreak(course: String) throws {
        var codes = Set<String>()
        for case let url as URL in try #require(FileManager.default.enumerator(at: LearnResources.root.appending(path: course), includingPropertiesForKeys: nil)) where url.pathExtension == "md" {
            let prose = try String(contentsOf: url, encoding: .utf8).replacing(#/```[\s\S]*?```/#, with: "")
            codes.formUnion(prose.matches(of: #/`([^`\n]+)`/#).map { String($0.1) })
        }
        #expect(codes.count > 100)
        let mono = NSFont.monospacedSystemFont(ofSize: 15, weight: .regular)
        func width(_ text: String) -> CGFloat { NSAttributedString(string: text, attributes: [.font: mono]).size().width }
        func splits(_ code: String) -> [String] {
            let before = "texto ", line = NSAttributedString(string: before + code + " depois", attributes: [.font: mono])
            let setter = CTTypesetterCreateWithAttributedString(line)
            // macOS doesn't break at a space followed by `.` or `:`: the piece takes the previous
            // word with it.
            let widest = code.split(separator: #/ (?![.:])/#).map { width(before + $0) }.max() ?? 0
            var places = Set<Int>()
            for limit in stride(from: widest + 1, to: line.size().width, by: 4) { places.insert(CTTypesetterSuggestLineBreak(setter, 0, Double(limit)) - before.utf16.count) }
            var found: [String] = []
            for place in places where 0 < place && place < code.utf16.count {
                let cut = String.Index(utf16Offset: place, in: code)
                let left = code[..<cut].split(separator: " ", omittingEmptySubsequences: false).last ?? ""
                let right = code[cut...].split(separator: " ", omittingEmptySubsequences: false).first ?? ""
                let piece = LineGlue.loosened(String(left + right)).text
                let isPathOrCompound = !piece.contains { "([{$".contains($0) } && left.contains(#/[\p{L}\d][\/\-]$/#) && right.contains(#/^[\p{L}\d]/#)
                if !left.isEmpty, piece.count <= LineGlue.longest, !isPathOrCompound { found.append("\(left)|\(right)") }
            }
            return found
        }
        var loose = 0
        for code in codes {
            let joined = course == "shell" ? code : MarkdownText.joined(code)
            #expect(splits(LineGlue.code(joined)).isEmpty, "\(code)")
            loose += splits(joined).count
        }
        if course == "shell" { #expect(loose > 0, "without the glue some must break, or the test sees nothing") }
    }

    /// The Shell's `${` broke between the `$` and the brace at the minimum window width, and later
    /// so did the `$(grep …)` of a command with spaces. Both fixes had a test, but on the piece
    /// alone. Here it is the chapter's paragraph, in SwiftUI's layout, at every width the column
    /// can have.
    @Test(arguments: [("expansoes", "`${"), ("funcoes", "`local "), ("sort-uniq", "`awk '{ n[$1]++ }'`"), ("tr-wc-head-tail", "$((B - A + 1))")])
    @MainActor func aCommandBreaksAtItsSpaces(chapter: String, code: String) throws {
        for language in ["pt", "en"] {
            let url = LearnResources.root.appending(path: "shell/\(language)/chapters/\(chapter).md")
            let paragraphs = try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
                .filter { $0.contains(code) && !$0.hasPrefix("|") && !$0.hasPrefix("#") }
            #expect(!paragraphs.isEmpty, "\(language)/\(chapter)")
            var loosely = 0, atSpaces = 0
            for paragraph in paragraphs {
                let glued = MarkdownText.attributed(paragraph, size: 17, design: .serif, joinsCode: false)
                let found = Self.splits(glued)
                #expect(found.pieces.isEmpty, "\(language)/\(chapter): \(found.pieces) em \(paragraph)")
                atSpaces += found.codes
                var loose = glued
                while let joiner = loose.range(of: "\u{2060}") { loose.removeSubrange(joiner) }
                loosely += Self.splits(loose).pieces.count
            }
            #expect(loosely > 0, "\(language)/\(chapter): without the glue some must break, or the test sees nothing")
            if chapter != "expansoes" { #expect(atSpaces > 0, "\(language)/\(chapter): the break must be able to land on the inner space") }
        }
    }

    /// Whoever copies a command from the text pastes it into Terminal: the glue stays on screen.
    @Test @MainActor func whatIsCopiedHasNoGlue() throws {
        let code = "local linhas=$(grep -c ana notas.txt)", board = NSPasteboard(name: .init("learn-things-copy-tests"))
        let bench = EditorBench(Text(MarkdownText.attributed("**Rode** `\(code)` e `a / 24`", size: 13)).textSelection(.enabled))
        let selection = try #require(bench.all(NSView.self).first?.subviews.first { $0.responds(to: #selector(NSResponder.selectAll)) })
        #expect(selection.tryToPerform(#selector(NSResponder.selectAll), with: nil))
        #expect((selection as? any NSServicesMenuRequestor)?.writeSelection?(to: board, types: [.string, .rtf]) == true)
        #expect(board.string(forType: .string)?.contains("$\u{2060}(") == true, "SwiftUI copies what it drew; if it stopped copying, `CleanCopy` is not needed")

        final class Copier: NSObject { @objc func copy(_ sender: Any?) {} }
        let cleaner = CleanCopy(board), target = Copier(), menu = NSMenu()
        menu.addItem(withTitle: "Copiar", action: #selector(Copier.copy(_:)), keyEquivalent: "c").target = target
        let press = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0, windowNumber: 0, context: nil,
                                                  characters: "c", charactersIgnoringModifiers: "c", isARepeat: false, keyCode: 8))
        #expect(menu.performKeyEquivalent(with: press))
        #expect(board.string(forType: .string) == "Rode \(code) e a / 24")
        let rich = try #require(board.data(forType: .rtf).flatMap { NSAttributedString(rtf: $0, documentAttributes: nil) })
        #expect(rich.string == "Rode \(code) e a / 24")
        #expect((rich.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)?.fontDescriptor.symbolicTraits.contains(.bold) == true, "o formatado continua formatado")
        withExtendedLifetime(cleaner) {}
    }

    private struct Sign: TextAttribute { let code: Int, piece: Int }

    private struct LineProbe: TextRenderer {
        final class Lines: @unchecked Sendable { var codes: [Int: Set<Int>] = [:], pieces: [Int: Set<Int>] = [:] }
        let lines: Lines

        func draw(layout: Text.Layout, in context: inout GraphicsContext) {
            for (number, line) in layout.enumerated() {
                for run in line {
                    guard let sign = run[Sign.self] else { continue }
                    lines.codes[sign.code, default: []].insert(number)
                    lines.pieces[sign.piece, default: []].insert(number)
                }
            }
        }
    }

    /// The pieces without spaces that end up on two lines at some width, and at how many widths a
    /// code span takes up two.
    @MainActor private static func splits(_ paragraph: AttributedString) -> (pieces: Set<String>, codes: Int) {
        var text = Text(verbatim: ""), pieces: [String] = [], codes = 0
        for run in paragraph.runs {
            guard run.inlinePresentationIntent?.contains(.code) == true else { text = Text("\(text)\(Text(AttributedString(paragraph[run.range])))"); continue }
            var rest = paragraph[run.range]
            while !rest.characters.isEmpty {
                let end = rest.characters.firstIndex(of: " ").map { rest.characters.index(after: $0) } ?? rest.endIndex
                let piece = AttributedString(rest[rest.startIndex..<end])
                text = Text("\(text)\(Text(piece).customAttribute(Sign(code: codes, piece: pieces.count)))")
                pieces.append(String(piece.characters))
                rest = rest[end...]
            }
            codes += 1
        }
        var split: Set<String> = [], over = 0
        for width in stride(from: 300, through: 760, by: 6) {
            let lines = LineProbe.Lines()
            let host = NSHostingView(rootView: text.textRenderer(LineProbe(lines: lines)).frame(width: CGFloat(width), alignment: .leading).fixedSize(horizontal: false, vertical: true))
            host.frame = NSRect(origin: .zero, size: host.fittingSize)
            if let image = host.bitmapImageRepForCachingDisplay(in: host.bounds) { host.cacheDisplay(in: host.bounds, to: image) }
            #expect(lines.pieces.count == pieces.count, "the drawing did not go through the probe")
            split.formUnion(lines.pieces.filter { $0.value.count > 1 }.map { pieces[$0.key] })
            if lines.codes.contains(where: { $0.value.count > 1 }) { over += 1 }
        }
        return (split, over)
    }
}
