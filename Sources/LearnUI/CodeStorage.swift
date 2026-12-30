import AppKit
import LearnCore

/// O texto do editor, com as linhas quebradas onde o `CodeWrap` diz.
///
/// O TextKit pergunta ao texto onde quebrar (`lineBreak(before:within:)`), e a resposta dele só serve para prosa: `$fil/e`.
/// Uma subclasse de `NSTextStorage` escrita em Swift responde o que se quiser, mas cada leitura de atributo passa a
/// atravessar a ponte, e uma tecla num arquivo de 200 linhas foi de 8 para 140 ms. Aqui a subclasse é da classe concreta
/// do sistema, feita na hora, como a do KVO: só este método muda.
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
        // `location` é a letra depois da que não coube.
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
