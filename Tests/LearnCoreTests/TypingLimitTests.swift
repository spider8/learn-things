import LearnCore
import Testing

/// The field keeps the longest prefix that fits, states the cap when it is reached and never ends
/// up with a line break.
@Test func theFieldStopsAtItsLimitAndSaysSo() {
    let letters = TypingLimit.characters(5)
    #expect(["", "abc", "abcde", "abcdef", "a\nb\r\nc"].map(letters.kept) == ["", "abc", "abcde", "abcde", "abc"])
    #expect(["", "abc", "abcde"].map { letters.note($0, .en) } == ["0/5", "3/5", "up to 5 characters"])
    #expect(letters.note("abcde", .pt) == "até 5 caracteres" && !letters.isReached("abcd") && letters.isReached("abcde"))
    // A family emoji is a single letter, and the cut doesn't split it.
    #expect(TypingLimit.characters(2).kept("a👩‍👩‍👧b") == "a👩‍👩‍👧")

    let words = TypingLimit.tokens(3, characters: 12) { $0.split(separator: " ").count }
    #expect(words.kept("a b c d") == "a b c " && words.kept("a b c") == "a b c")
    #expect(words.note("a b", .en) == "2/3 tokens" && words.note("a b c", .en) == "up to 3 tokens")
    // A token that is too long doesn't fit in the drawing either, and then the cap you read is the
    // letter one.
    #expect(words.kept("abcdefghijklmnop") == "abcdefghijkl" && words.note("abcdefghijkl", .pt) == "até 12 caracteres")
}

/// A figure of `a` and `b` keeps only those two, says why the rest didn't get in and doesn't blame
/// whoever used uppercase.
@Test func theFieldNamesTheLettersItTakes() {
    let pair = TypingLimit.characters(4, letters: .upTo("b")), latin = TypingLimit.characters(4, letters: .upTo("z"))
    #expect(["Ab", "a1b", "xyz", "aabbaa", "é", ""].map(pair.kept) == ["ab", "ab", "", "aabb", "", ""])
    #expect(["Ab", "a1b", "xyz", "aabbaa", "é", ""].map(pair.refuses) == [false, true, true, false, true, false])
    #expect(latin.kept("Zé 9z") == "zz" && latin.refuses("é") && !TypingLimit.characters(4).refuses("é9"))
    #expect(pair.note("ab", refused: true, .pt) == "só a e b" && latin.note("", refused: true, .en) == "only a to z" && pair.note("ab", .en) == "2/4")
}
