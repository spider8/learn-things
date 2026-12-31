import LearnCore
/// How many times the rules are called to parse `((…(1)…))`, with and without packrat's cache, for
/// each depth from 1 to the requested one.
public struct PackratPoint: Decodable, Sendable, Hashable, Identifiable {
    public let depth: Int
    public let naive: Int
    public let memo: Int
    /// The parsed input, with `depth` pairs of parentheses.
    public let src: String

    public var id: Int { depth }
    /// Rounded like the original, with `Math.round`.
    public var ratio: Int { Int((Double(naive) / Double(memo)).rounded()) }
}

extension GuideEngine {
    /// Without a cache, depth 12 makes more than 3 million calls (half a second): the deadline for
    /// this computation is longer than for the others.
    public func packratCalls(upTo depth: Int = 12) -> [PackratPoint] {
        define(Self.packratBridge)
        return (try? evaluate("__packrat(\(depth))", timeLimit: max(timeLimit, 10))) ?? []
    }

    private static let packratBridge = """
    function __packrat(max) {
      const out = [];
      for (let d = 1; d <= max; d++) {
        const memo = Engine.pegCalls(d, true);
        out.push({ depth: d, naive: Engine.pegCalls(d, false).calls, memo: memo.calls, src: memo.src });
      }
      return out;
    }
    """
}
