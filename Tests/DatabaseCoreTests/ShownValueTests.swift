import Testing
import PieceCore

/// Um texto de milhares de letras iguais diz quantas são, e um byte que não é UTF-8 aparece pelo código.
@Test(arguments: [
    ("'x'.repeat(4055)", #""x" × 4055"#),
    ("'ab' + ' '.repeat(30) + 'c'", #""ab" + " " × 30 + "c""#),
    ("'x'.repeat(23)", #""xxxxxxxxxxxxxxxxxxxxxxx""#),
    (#"'a\ufffd\u200bé\u0001'"#, #""a\ufffd\u200bé\u0001""#),
    ("'😀'.repeat(30)", #""😀" × 30"#),
    ("''", #""""#),
])
func longAndUnreadableTextIsReadable(value: String, shown: String) async throws {
    let varint = try #require(checkpoint("varint", .pt))
    let code = "function varintLength(v: number): number { console.log([\(value)]); return 0; }\n"
    let logs = try #require(await results(varint, code, language: .pt)).flatMap(\.logs)
    #expect(logs.first == "[\(shown)]")
}
