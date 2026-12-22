import Foundation
import Testing
@testable import EditorUI

/// O desenho do buraco no painel do Editor de bolso: o que aparece mais o que ficou de fora é o
/// array inteiro, em qualquer lugar do texto.
struct GapWindowTests {
    /// O `buffer` como a página o manda: até 24 células de cada lado do buraco.
    private func buffer(_ before: String, gap: Int, _ after: String) throws -> PageState.Buffer {
        let start = before.utf16.count
        let json: [String: Any] = [
            "kind": "gap", "size": start + gap + after.utf16.count, "gapStart": start, "gapEnd": start + gap,
            "before": String(before.suffix(24)), "after": String(after.prefix(24)),
        ]
        return try JSONDecoder().decode(PageState.Buffer.self, from: JSONSerialization.data(withJSONObject: json))
    }

    @Test(arguments: [0, 1, 5, 40], [0, 1, 5, 40])
    func nothingIsLostAndTheRowFits(before: Int, after: Int) throws {
        for gap in [0, 1, 3, 4, 500] {
            for columns in [7, 10, 12, 18] {
                let window = GapWindow(try buffer(String(repeating: "a", count: before), gap: gap, String(repeating: "b", count: after)), columns: columns)
                #expect(window.before.count + window.hiddenBefore == before)
                #expect(window.after.count + window.hiddenAfter == after)
                #expect(window.gapColumns == min(gap, 3))
                let used = window.before.count + window.gapColumns + max(window.after.count, 1)
                #expect(used == min(columns, before + window.gapColumns + max(after, 1)))
            }
        }
    }

    @Test func theTextShownTouchesTheGap() throws {
        let window = GapWindow(try buffer("0123456789", gap: 16, "abcdefghij"), columns: 10)
        #expect(String(window.before) == "789")
        #expect(String(window.after) == "abcd")
    }

    @Test func anEmojiTakesTwoCellsOfTheArray() throws {
        let window = GapWindow(try buffer("um dois 🙂", gap: 4, "tres"), columns: 7)
        #expect(String(window.before) == " 🙂")
        #expect(window.hiddenBefore == 7)
    }
}
