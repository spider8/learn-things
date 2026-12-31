import Foundation
import os

/// TypeScript autocomplete: reads the learner's code and the course's declarations and says what
/// fits after the dot. When it doesn't know the type, it suggests nothing: a wrong list would teach
/// wrong.
public final class TypeScriptCompleter: Sendable {
    /// A text with declarations that hold in the learner's code.
    public struct Library: Sendable {
        let text: String
        let showsDocs: Bool

        /// `showsDocs` takes the comments of `text` to completion. Only when they are in the
        /// learner's language.
        public init(_ text: String, showsDocs: Bool = false) {
            self.text = text
            self.showsDocs = showsDocs
        }
    }

    private let language: AppLanguage
    private let courseLibraries: [Library]
    private let files = OSAllocatedUnfairLock<[TSSource]?>(initialState: nil)

    /// In `libraries`, what comes first wins. The language's own declarations go in at the end.
    public init(language: AppLanguage, libraries: [Library]) {
        self.language = language
        courseLibraries = libraries
    }

    /// Reads the course's declarations before the first question.
    public func warmUp() async { await Task.detached(priority: .utility) { _ = self.libraries() }.value }

    private func libraries() -> [TSSource] {
        files.withLock { cached in
            if let cached { return cached }
            let builtins = (try? String(contentsOf: LearnResources.typeScriptBuiltins(language), encoding: .utf8)) ?? ""
            let read = (courseLibraries + [Library(builtins, showsDocs: true)]).enumerated().map { i, library in
                TSSource(id: i + 1, text: library.text, isLibrary: true, showsDocs: library.showsDocs)
            }
            cached = read
            return read
        }
    }

    public func complete(_ text: String, at caret: Int, requested: Bool) -> CompletionList? {
        let source = TSSource(id: 0, text: text, isLibrary: false)
        let tokens = source.tokens
        guard caret >= 0, caret <= tokens.text.length, !isInsideLiteral(tokens, caret) else { return nil }

        // The symbol that ends at the cursor or contains it is the partial word; `after` is the one
        // following it.
        let next = tokens.all.firstIndex { $0.end >= caret } ?? tokens.count
        let word = tokens[next].flatMap { $0.kind == .word && $0.start < caret ? $0 : nil }
        if word == nil, let token = tokens[next], token.kind == .number, token.start < caret { return nil }
        let before = word != nil ? next - 1 : (tokens[next].map { $0.end == caret && $0.start < caret ? next : next - 1 } ?? next - 1)
        let start = word?.start ?? caret
        let range = NSRange(location: start, length: caret - start)
        let prefix = tokens.text.substring(with: range)
        let isCalled = isFollowedByCall(tokens.text, word?.end ?? caret)

        let resolver = TSResolver(files: [source] + libraries())
        var items: [CompletionItem]
        if tokens.isMark(before, ".") || tokens.isMark(before, "?.") {
            let type = resolver.ending(source, at: before - 1)
            // `private` is only reachable from inside the class itself.
            let owner: String? = if case .named(let name, _) = resolver.resolve(type) { name } else if case .typeOf(let name) = resolver.resolve(type) { name } else { nil }
            let inside = owner != nil && resolver.enclosingClass(source, before) == owner
            items = resolver.members(of: type, inside: inside)
                .filter { !$0.isQuoted && !$0.name.hasPrefix("__") }
                .map { item($0.name, $0.isMethod ? .method : .property, $0.signature, $0.doc, $0.type, isCalled: isCalled) }
        } else {
            guard requested else { return nil }
            items = resolver.names(after: before).map { found in
                if let binding = found.binding {
                    return item(found.name, binding.isFunction ? .function : .variable, binding.signature, binding.doc, binding.type, isCalled: isCalled)
                }
                return item(found.name, .type, found.declaration?.signature ?? found.name, found.declaration?.doc ?? "", nil, isCalled: true)
            }
        }
        items = Self.filter(items, prefix)
        // It's already written: Enter has to go back to opening a line.
        if items.count == 1, items[0].insertion == prefix { return nil }
        return items.isEmpty ? nil : CompletionList(range: range, items: items)
    }

    private func item(_ name: String, _ kind: CompletionItem.Kind, _ signature: String, _ doc: String, _ type: TSType?, isCalled: Bool) -> CompletionItem {
        guard kind == .method || kind == .function, !isCalled else {
            return CompletionItem(name: name, kind: kind, signature: signature, doc: doc)
        }
        let takesNothing = if case .function(let f)? = type { f.parameters.isEmpty } else { false }
        let length = (name as NSString).length
        return CompletionItem(name: name, kind: kind, signature: signature, doc: doc, insertion: name + "()", caret: length + (takesNothing ? 2 : 1))
    }

    /// First the ones that start as typed; then, ignoring case, the ones that start that way and
    /// the ones that contain it. In `Math.s`, `sin` comes before `SQRT2`.
    private static func filter(_ items: [CompletionItem], _ prefix: String) -> [CompletionItem] {
        guard !prefix.isEmpty else { return items }
        let typed = prefix.lowercased()
        func rank(_ name: String) -> Int? {
            if name.hasPrefix(prefix) { return 0 }
            let name = name.lowercased()
            return name.hasPrefix(typed) ? 1 : name.contains(typed) ? 2 : nil
        }
        let ranked = items.map { ($0, rank($0.name)) }
        return (0...2).flatMap { wanted in ranked.filter { $0.1 == wanted }.map(\.0) }
    }

    private func isFollowedByCall(_ text: NSString, _ i: Int) -> Bool {
        i < text.length && text.character(at: i) == 0x28
    }

    private func isInsideLiteral(_ tokens: TSTokens, _ caret: Int) -> Bool {
        let text = tokens.text
        func isLineComment(_ r: NSRange) -> Bool { text.substring(with: NSRange(location: r.location, length: min(2, r.length))) == "//" }
        // A line comment goes to the end of the line, and the cursor at the end is still in it.
        if tokens.comments.contains(where: { $0.location < caret && (caret < NSMaxRange($0) || (caret == NSMaxRange($0) && isLineComment($0))) }) { return true }
        return tokens.literals.contains { $0.location < caret && caret < NSMaxRange($0) }
            || tokens.literals.contains { r in
                // With nothing closing it, the string is still being typed.
                guard caret == NSMaxRange(r) else { return false }
                let first = text.character(at: r.location), last = text.character(at: NSMaxRange(r) - 1)
                return first == 0x2F ? false : r.length < 2 || first != last && first != 0x7D
            }
    }
}
