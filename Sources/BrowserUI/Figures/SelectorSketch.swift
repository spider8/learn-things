import Foundation
import LearnCore

/// A selector from the course split into parts, with its specificity, and the path of matching it
/// against an element. The test compares the reading, the arithmetic, and each match with those of
/// the reference engine.
nonisolated struct SelectorSketch: Equatable, Sendable {
    enum Kind: Sendable { case id, className, type, universal, combinator }

    struct Part: Equatable, Sendable {
        let text: String
        let kind: Kind
    }

    struct Compound: Equatable, Sendable {
        var tag: String?
        var ids: [String] = []
        var classes: [String] = []
        /// How it connects to the one on the left: `>` or a space; nil for the first one.
        var child: Bool?

        var text: String { (tag ?? "") + ids.map { "#" + $0 }.joined() + classes.map { "." + $0 }.joined() }
    }

    let compounds: [Compound]
    /// The parts in the order they were written.
    let parts: [Part]
    var specificity: [Int] {
        [.id, .className, .type].map { kind in parts.filter { $0.kind == kind }.count }
    }

    /// Why a figure can't read what was typed. The course's style sheet accepts a list; the figure
    /// asks about one selector at a time.
    static func refusal(of source: String, _ lang: AppLanguage) -> String? {
        guard SelectorSketch(source) == nil else { return nil }
        let pieces = source.split(separator: ",", omittingEmptySubsequences: false)
        return pieces.count > 1 && pieces.allSatisfy { SelectorSketch(String($0)) != nil }
            ? lang.t("One selector at a time: a list is several.", "Um seletor de cada vez: uma lista são vários.")
            : lang.t("The course does not read this selector.", "O curso não lê este seletor.")
    }

    /// Nil for what the course doesn't read, including a comma-separated list.
    init?(_ source: String) {
        let text = Array(source.trimmingCharacters(in: .whitespacesAndNewlines).unicodeScalars)
        var compounds: [Compound] = [], parts: [Part] = []
        var current: Compound?, combinator: Bool?
        var i = 0

        func name(at start: Int) -> String? {
            func opens(_ k: Int) -> Bool { k < text.count && (isNameStart(text[k])) }
            guard opens(start) || start < text.count && text[start] == "-" && (opens(start + 1) || start + 1 < text.count && text[start + 1] == "-") else { return nil }
            return String(String.UnicodeScalarView(text[start...].prefix { isNameStart($0) || ("0"..."9").contains($0) || $0 == "-" }))
        }

        while i < text.count {
            let c = text[i]
            if isSpace(c) || c == ">" {
                guard let done = current else { return nil }
                compounds.append(done)
                current = nil
                let run = text[i...].prefix { isSpace($0) || $0 == ">" }
                let arrows = run.filter { $0 == ">" }.count
                guard arrows < 2 else { return nil }
                combinator = arrows == 1
                parts.append(Part(text: arrows == 1 ? ">" : " ", kind: .combinator))
                i += run.count
                continue
            }
            var compound = current ?? Compound(child: combinator)
            let bare = compound.tag == nil && compound.ids.isEmpty && compound.classes.isEmpty
            if c == "*", bare {
                compound.tag = "*"
                parts.append(Part(text: "*", kind: .universal))
                i += 1
            } else if c == "#" || c == ".", let word = name(at: i + 1) {
                if c == "#" { compound.ids.append(word) } else { compound.classes.append(word) }
                parts.append(Part(text: String(c) + word, kind: c == "#" ? .id : .className))
                i += 1 + word.unicodeScalars.count
            } else if bare, let word = name(at: i) {
                compound.tag = word.lowercased()
                parts.append(Part(text: word, kind: .type))
                i += word.unicodeScalars.count
                // `rgb(` is a function, not a name.
                if i < text.count, text[i] == "(" { return nil }
            } else {
                return nil
            }
            current = compound
        }
        guard let last = current else { return nil }
        self.compounds = compounds + [last]
        self.parts = parts
    }

    // MARK: matching

    struct Element: Identifiable, Sendable {
        let id: Int
        let parent: Int?
        let tag: String
        var classes: [String] = []
        var label: String { tag + classes.map { "." + $0 }.joined() }
    }

    /// A question: does the compound `compound` fit the element `element`?
    struct Check: Equatable, Sendable {
        let compound: Int
        let element: Int
        let fits: Bool
        /// The pairs that hold so far, including this one if it fit.
        let chosen: [Int: Int]
        /// The compound to the left failed, and this one tries an ancestor further up.
        let returned: Bool
    }

    /// The questions in the order the engine asks them, and the answer.
    func checks(_ element: Int, in tree: [Element]) -> (checks: [Check], matches: Bool) {
        var checks: [Check] = []
        var chosen: [Int: Int] = [:]

        func fits(_ element: Element, _ compound: Compound) -> Bool {
            (compound.tag == nil || compound.tag == "*" || compound.tag == element.tag)
                && compound.ids.isEmpty && compound.classes.allSatisfy(element.classes.contains)
        }
        func go(_ id: Int, _ k: Int) -> Bool {
            guard let element = tree.first(where: { $0.id == id }) else { return false }
            let ok = fits(element, compounds[k])
            let returned = checks.last.map { $0.compound < k } ?? false
            chosen = chosen.filter { $0.key > k }
            if ok { chosen[k] = id }
            checks.append(Check(compound: k, element: id, fits: ok, chosen: chosen, returned: returned))
            if !ok || k == 0 { return ok }
            var parent = element.parent
            if compounds[k].child == true { return parent.map { go($0, k - 1) } ?? false }
            while let above = parent {
                if go(above, k - 1) { return true }
                parent = tree.first { $0.id == above }?.parent
            }
            return false
        }
        let matches = go(element, compounds.count - 1)
        return (checks, matches)
    }
}

nonisolated private func isNameStart(_ c: Unicode.Scalar) -> Bool {
    ("a"..."z").contains(c) || ("A"..."Z").contains(c) || c == "_" || c.value >= 0x80
}
nonisolated private func isSpace(_ c: Unicode.Scalar) -> Bool { [" ", "\t", "\n"].contains(c) }
