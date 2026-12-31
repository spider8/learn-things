import AppKit
import LearnCore

/// The editor's text, with lines broken where `CodeWrap` says.
///
/// TextKit asks the text where to break (`lineBreak(before:within:)`), and its answer only works
/// for prose: `$fil/e`. An `NSTextStorage` subclass written in Swift answers whatever you want, but
/// every attribute read then crosses the bridge, and a keystroke in a 200-line file went from 8 to
/// 140 ms. Here the subclass is of the system's concrete class, made on the spot, like KVO's: only
/// this method changes.
@MainActor enum CodeStorage {
    static func make() -> NSTextStorage {
        let storage = NSTextStorage()
        if let type = subclass(of: storage) { object_setClass(storage, type) }
        return storage
    }

    private static var made: AnyClass?

    private static func subclass(of storage: NSTextStorage) -> AnyClass? {
        if let made { return made }
        let selector = #selector(NSAttributedString.lineBreak(before:within:))
        guard let base = object_getClass(storage), let old = class_getInstanceMethod(base, selector),
              let new = objc_allocateClassPair(base, "LearnThingsCodeStorage", 0) else { return nil }
        // `location` is the letter after the one that didn't fit.
        let answer: @convention(block) (NSTextStorage, Int, NSRange) -> Int = { storage, location, range in
            let text = storage.mutableString
            let point = CodeWrap.breakPoint(in: text, from: range.location, overflow: location - 1)
            return point < text.length ? text.rangeOfComposedCharacterSequence(at: point).location : point
        }
        class_addMethod(new, selector, imp_implementationWithBlock(answer), method_getTypeEncoding(old))
        objc_registerClassPair(new)
        made = new
        return new
    }
}
