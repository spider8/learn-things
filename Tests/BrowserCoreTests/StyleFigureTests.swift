import Foundation
import LearnCore
import Testing
@testable import BrowserCore
@testable import BrowserUI

/// The style figures show what the reference engine computes.

@Test(arguments: CascadeSketch.Question.allCases)
func cascadeFigureSortsLikeTheEngine(question: CascadeSketch.Question) async throws {
    let author: [CascadeSketch.RuleID] = [.gray, .teal, .note, .inDiv]
    func subsets(_ ids: [CascadeSketch.RuleID]) -> [Set<CascadeSketch.RuleID>] {
        ids.reduce([[]]) { sets, id in sets + sets.map { $0.union([id]) } }
    }
    // Every toggle, every `!` and the swap of the first two author rules.
    var sketches: [CascadeSketch] = []
    for on in subsets(CascadeSketch.RuleID.allCases) {
        for important in subsets(author + [.inline]) where important.isSubset(of: on) {
            for swapped in [false, true] { sketches.append(CascadeSketch(on: on, important: important, swapped: swapped)) }
        }
    }
    struct Case: Encodable { let agent, author, inline: String }
    let cases = sketches.map { sketch in
        func css(_ origin: CascadeSketch.Origin) -> String {
            sketch.rules.filter { $0.origin == origin && sketch.on.contains($0.id) }.map { rule in
                let block = rule.declarations.map { sketch.text($0, of: rule) }.joined(separator: "; ")
                return origin == .inline ? block : "\(rule.selector) { \(block) }"
            }.joined(separator: "\n")
        }
        return Case(agent: css(.agent), author: css(.author), inline: css(.inline))
    }
    let winners = try await reference("""
        return \(String(decoding: JSONEncoder().encode(cases), as: UTF8.self)).map(c => {
          const p = '<p class="note" style="' + c.inline + '">x</p>';
          const el = find(P.buildTree(P.tokenize('<!DOCTYPE html>' + (\(question.inDiv) ? '<div>' + p + '</div>' : p))), 'p');
          const sheets = [{ origin: 'agent', rules: P.parseStylesheet(c.agent) }, { origin: 'author', rules: P.parseStylesheet(c.author) }];
          const won = P.cascade(el, sheets, P)['\(question.property)'];
          return won ? cssText(won) : '';
        });
        """, as: [String].self)
    for (sketch, winner) in zip(sketches, winners) {
        #expect(sketch.candidates(question).last?.value ?? "" == winner, "\(sketch)")
    }
}

/// With the winner removed, the next one in line wins: this checks every position in the line, not
/// just the last.
@Test(arguments: CascadeSketch.Question.allCases)
func cascadeQueueIsTheOrderOfDefeat(question: CascadeSketch.Question) {
    var sketch = CascadeSketch(on: Set(CascadeSketch.RuleID.allCases))
    let queue = sketch.candidates(question)
    for candidate in queue.reversed() {
        #expect(sketch.candidates(question).last == candidate)
        sketch.on.remove(candidate.id)
    }
    #expect(sketch.candidates(question).isEmpty)
}

@Test func cascadeFigureCountsSpecificity() async throws {
    for rule in CascadeSketch.all where rule.origin != .inline {
        let counts = try await reference("return P.parseSelectors(P.tokenizeCSS(\(js(rule.selector))))[0].specificity;", as: [Int].self)
        #expect(counts == rule.specificity, "\(rule.selector)")
    }
    for (name, hex) in CascadeSketch.colors.merging(InheritSketch.colors, uniquingKeysWith: { $1 }) {
        let color = try await reference("return NAMED_COLORS['\(name)'];", as: String?.self)
        #expect(color.flatMap { UInt32($0, radix: 16) } == hex, "\(name)")
    }
}

// MARK: selectors

private let selectorPieces = [".a", ".b", ".c", ".x", "div", "p", "span", "body", "html", "*", "#main", "section", " ", " ", " > ", ">", ",", ":hover", "DIV", "-x", "[a]", "+"]

/// Short combinations of the pieces above, good and bad.
private let selectorsToTry: [String] = {
    var all = SelectorMatchFigure.examples.map(\.selector) + SpecificityFigure.pairs.flatMap { [$0.0, $0.1] }
    for a in selectorPieces {
        for b in selectorPieces {
            all.append(a + b)
            for c in selectorPieces { all.append(a + b + c) }
        }
    }
    let simple = [".a", ".b", ".c", "div", "p", "span", "*"]
    for a in simple { for b in simple { for c in simple { for (x, y) in [(" ", " "), (" > ", " "), (" ", " > "), (" > ", " > ")] { all.append(a + x + b + y + c) } } } }
    return all
}()

@Test func selectorFiguresReadLikeTheEngine() async throws {
    let engine = try await reference("""
        return \(js(selectorsToTry)).map(text => {
          const list = P.parseSelectors(P.tokenizeCSS(text));
          return list && list.length === 1 ? list[0].specificity : null;
        });
        """, as: [[Int]?].self)
    var wrong: [String] = []
    for (text, counts) in zip(selectorsToTry, engine) where SelectorSketch(text)?.specificity != counts {
        // The engine reads a comma-separated list, and these figures, which compare one selector at
        // a time, don't.
        wrong.append("\(text): \(String(describing: SelectorSketch(text)?.specificity)), e não \(String(describing: counts))")
    }
    #expect(wrong.isEmpty, "\(wrong.count)\n\(wrong.prefix(20).joined(separator: "\n"))")
}

/// Every question in the figure, in order: the test records the calls to the engine's `matchesCompound`.
@Test func selectorMatchFigureAsksTheEnginesQuestions() async throws {
    struct Asked: Decodable, Sendable { let checks: [String]; let matches: Bool }
    let sketches = selectorsToTry.compactMap { text in SelectorSketch(text).map { (text, $0) } }
    let answers = try await reference("""
        const nodes = [];
        const collect = node => { if (node.kind === 'element' && node.tag !== 'head') nodes.push(node); node.children && node.children.forEach(collect); };
        collect(P.buildTree(P.tokenize(\(js(SelectorMatchFigure.page)))));
        const original = matchesCompound;
        return \(js(sketches.map(\.0))).map(text => nodes.map((el, i) => {
          const selector = P.parseSelectors(P.tokenizeCSS(text))[0];
          const calls = [];
          matchesCompound = (e, compound, ...rest) => {
            const fits = original(e, compound, ...rest);
            calls.push([selector.compounds.indexOf(compound), nodes.indexOf(e), fits].join(' '));
            return fits;
          };
          return { matches: P.matches(el, selector), checks: calls };
        }));
        """, as: [[Asked]].self)
    #expect(answers.first?.count == SelectorMatchFigure.tree.count)
    for ((text, sketch), perElement) in zip(sketches, answers) {
        for (id, asked) in perElement.enumerated() {
            let (checks, matches) = sketch.checks(id, in: SelectorMatchFigure.tree)
            #expect(matches == asked.matches, "\(text) em \(id)")
            #expect(checks.map { "\($0.compound) \($0.element) \($0.fits)" } == asked.checks, "\(text) em \(id)")
        }
    }
}

// MARK: values

@Test func valueStagesFigureMatchesTheEngine() async throws {
    struct Values: Decodable, Sendable { let cascaded, computed: [String?]; let used: [Double] }
    var sketches: [ValueStages] = []
    for parentWidth in [200, 333, 555, 784] {
        for parentFont in [10, 13, 16, 17, 32] {
            for width in ValueStages.Width.allCases {
                for font in ValueStages.Font.allCases {
                    sketches.append(ValueStages(parentWidth: parentWidth, parentFont: parentFont, width: width, font: font))
                }
            }
        }
    }
    let pages = sketches.map { "<!DOCTYPE html><div style=\"width: \($0.parentWidth)px; font-size: \($0.parentFont)px\"><p style=\"\($0.style)\">x</p></div>" }
    let answers = try await reference("""
        const names = \(js(ValueStages.properties));
        return \(js(pages)).map(html => {
          const page = render(html, 1200, P);
          const el = find(page.document, 'p');
          const box = boxFor(page.root, el);
          const declared = P.cascade(el, page.sheets, P);
          return {
            cascaded: names.map(n => declared[n] ? cssText(declared[n]) : null),
            computed: names.map(n => String(page.styles.get(el)[n])),
            used: [box.width, box.margin.left, box.style['font-size']],
          };
        });
        """, as: [Values].self)
    func text(_ value: ValueStages.Value) -> String? {
        switch value {
        case .word(let word): word
        case .pixels(let pixels): shortNumber(pixels, .en)
        case .none: nil
        }
    }
    for (sketch, values) in zip(sketches, answers) {
        #expect(sketch.values(.cascaded).map(text) == values.cascaded, "\(sketch)")
        #expect(sketch.values(.computed).map(text) == values.computed, "\(sketch)")
        #expect(sketch.values(.used) == values.used.map { .pixels($0) }, "\(sketch)")
    }
}

/// What each one declares, inherits or resets, and where the box starts.
@Test func inheritFigureMatchesTheEngine() async throws {
    struct Element: Decodable, Sendable { let color: [Double]; let margin: Double; let left: Double? }
    var sketches: [InheritSketch] = [InheritSketch()]
    for gift in InheritSketch.Gift.allCases {
        for node in InheritSketch.tags.indices {
            for before in [InheritSketch(), InheritSketch(color: [nil, nil, nil, nil], margin: [nil, nil, nil, nil])] {
                var sketch = before
                sketch.give(gift, to: node)
                sketches.append(sketch)
                sketch.give(.inheritMargin, to: 3)
                sketches.append(sketch)
            }
        }
    }
    // "What if margin were inherited?" is each one asking for `inherit` on its own.
    let asInherited = sketches.map { sketch in
        var all = sketch
        for i in all.margin.indices where all.margin[i] == nil { all.margin[i] = -1 }
        return all
    }
    for (sketch, all) in zip(sketches, asInherited) {
        var toggled = sketch
        toggled.marginInherits = true
        #expect(toggled.computed.map(\.margin) == all.computed.map(\.margin))
        #expect(toggled.computed.map(\.color) == all.computed.map(\.color))
    }
    sketches += asInherited
    let pages = sketches.map { sketch -> String in
        // The course's body starts with no margin: the example's margin is the one the learner gives it.
        let tags: [String] = InheritSketch.tags.enumerated().map { "<\($1) style=\"\(sketch.style($0))\">" }
        return "<!DOCTYPE html><style>body, p { margin: 0 }</style>\(tags.joined(separator: ""))x"
    }
    let answers = try await reference("""
        return \(js(pages)).map(html => {
          const page = render(html, 800, P);
          return \(js(InheritSketch.tags)).map(tag => {
            const el = find(page.document, tag), style = page.styles.get(el), box = boxFor(page.root, el);
            return { color: style.color, margin: style['margin-left'], left: tag === 'b' ? null : box.x };
          });
        });
        """, as: [[Element]].self)
    for (sketch, elements) in zip(sketches, answers) {
        let computed = sketch.computed
        #expect(computed.map { Double($0.margin) } == elements.map(\.margin), "\(sketch)")
        #expect(computed.map { InheritSketch.colors[$0.color] } == elements.map { UInt32($0.color[0]) << 16 | UInt32($0.color[1]) << 8 | UInt32($0.color[2]) }, "\(sketch)")
        for i in 0..<3 { #expect(Double(computed[...i].map(\.margin).reduce(0, +)) == elements[i].left, "\(sketch)") }
    }
}

@Test func emFigureMatchesTheEngine() async throws {
    var sketches: [EmSketch] = []
    // The course doesn't read `rem`: the figure does the math from the spec, always over html's 16px.
    for unit in [EmSketch.Unit.em, .percent] {
        for tenths in 8...15 { for onlyFirst in [false, true] { sketches.append(EmSketch(unit: unit, tenths: tenths, onlyFirst: onlyFirst)) } }
    }
    let pages = sketches.map { sketch -> String in
        let tags: [String] = EmSketch.tags.enumerated().map { "<\($1)\(sketch.onlyFirst && $0 > 0 ? "" : " style=\"font-size: \(sketch.css)\"")>" }
        return "<!DOCTYPE html>\(tags.joined(separator: ""))x"
    }
    let sizes = try await reference("""
        return \(js(pages)).map(html => { const page = render(html, 800, P); return \(js(EmSketch.tags)).map(tag => page.styles.get(find(page.document, tag))['font-size']); });
        """, as: [[Double]].self)
    for (sketch, sizes) in zip(sketches, sizes) {
        for (mine, engine) in zip(sketch.sizes, sizes) { #expect(abs(mine - engine) < 1e-9, "\(sketch)") }
    }
    #expect(EmSketch().sizes == [24, 36, 54])
    #expect(EmSketch(unit: .rem).sizes == [24, 24, 24])
}

@Test func rulerFigureCutsLikeTheEngine() async throws {
    let values = (0...1000).map { 2 + Double($0) / 1000 } + (0...62).map { 120 + Double($0) / 1000 }
    let cut = try await reference("return \(values).map(layoutUnit);", as: [Double].self)
    #expect(values.map(SixtyFourths.cut) == cut)
}

@Test func lineHeightFigureMatchesTheEngine() async throws {
    let heights = try await reference("""
        return ['150%', '1.5'].map(value => {
          const page = render('<!DOCTYPE html><div style="font-size: 10px; line-height: ' + value + '"><h1 style="font-size: 32px">x</h1></div>', 800, P);
          return boxFor(page.root, find(page.document, 'h1')).height;
        });
        """, as: [Double].self)
    #expect(heights == [Double(InheritedLineHeight.fromPercent), Double(InheritedLineHeight.fromNumber)])
}

/// The course does read a list, and it's the figure that asks about one selector at a time.
@Test func aRefusedSelectorSaysWhy() {
    let list = "One selector at a time: a list is several.", unread = "The course does not read this selector."
    for source in [".b, p", "a,b,c", "div p , .x > p"] { #expect(SelectorSketch.refusal(of: source, .en) == list, "\(source)") }
    for source in ["div:hover", "p > > span", ".b,", ",", "", " ", ">", "p[x]", ".b, p:hover", "é.", "."] { #expect(SelectorSketch.refusal(of: source, .en) == unread, "\(source)") }
    for source in ["p", ".b p", "é", "*", "#x.y > z"] { #expect(SelectorSketch.refusal(of: source, .en) == nil, "\(source)") }
}
