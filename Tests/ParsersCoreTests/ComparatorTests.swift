import Foundation
import JavaScriptCore
import Testing
@testable import ParsersCore

/// The `__eq` the harness uses to compare a result with the expected value.
private func equal(_ a: String, _ b: String) -> Bool {
    let ctx = JSContext()!
    ctx.evaluateScript(try! RuntimeSources.load(for: .en).shared)
    let result = ctx.evaluateScript("__eq(\(a), \(b))")!
    #expect(ctx.exception == nil)
    return result.toBool()
}

@Test(arguments: [
    ("Infinity", "0"),
    ("0", "Infinity"),
    ("Infinity", "-Infinity"),
    ("Infinity", "Number.MAX_VALUE"),
    ("-Infinity", "-Number.MAX_VALUE"),
    ("[1, Infinity]", "[1, 0]"),
    ("{ v: Infinity }", "{ v: 2 }"),
    ("1", "1.0001"),
    ("NaN", "0"),
    ("{}", #"JSON.parse('{"__proto__":1}')"#),
    ("{ a: {} }", #"JSON.parse('{"a":{"__proto__":{"b":[2]}}}')"#),
])
func comparatorRejects(_ pair: (String, String)) {
    #expect(!equal(pair.0, pair.1), "\(pair.0) should differ from \(pair.1)")
}

@Test(arguments: [
    ("Infinity", "Infinity"),
    ("-Infinity", "-Infinity"),
    ("NaN", "NaN"),
    ("0.1 + 0.2", "0.3"),
    ("1e20 + 1", "1e20"),
    ("[0.1 + 0.2, 2]", "[0.3, 2]"),
    (#"JSON.parse('{"a":{"__proto__":{"b":[2]}}}')"#, #"JSON.parse('{"a":{"__proto__":{"b":[2]}}}')"#),
])
func comparatorAccepts(_ pair: (String, String)) {
    #expect(equal(pair.0, pair.1), "\(pair.0) should equal \(pair.1)")
}
