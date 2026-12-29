import Foundation

/// Lê a S-expressão que os exercícios de Pratt devolvem, `"(+ 1 (* 2 3))"`, para desenhá-la.
public enum SExpression {
    /// nil quando o texto não é uma lista: um número solto, um objeto, uma lista sem fechar.
    public static func tree(_ text: String) -> GuideTree? {
        let words = text.trimmingCharacters(in: ["\""])
            .replacing("(", with: " ( ").replacing(")", with: " ) ")
            .split(separator: " ").map(String.init)
        var rest = words[...]
        guard rest.first == "(", let tree = read(&rest), rest.isEmpty else { return nil }
        return tree.numbered
    }

    private static func read(_ words: inout ArraySlice<String>) -> TreeSketch? {
        guard let word = words.popFirst(), word != ")" else { return nil }
        guard word == "(" else {
            return TreeSketch(word, kind: word.allSatisfy(\.isNumber) ? "num" : word.contains(where: \.isLetter) ? "id" : "op")
        }
        var items: [TreeSketch] = []
        while let next = words.first, next != ")" {
            guard let item = read(&words) else { return nil }
            items.append(item)
        }
        guard words.popFirst() == ")", items.count > 1 else { return nil }
        // O fatorial fica depois do operando, como no texto: (x !).
        let head = items.count == 2 && items[1].label == "!" && items[1].children.isEmpty ? items.remove(at: 1) : items.removeFirst()
        return TreeSketch(head.label, kind: "op", items)
    }
}
