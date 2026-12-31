import Foundation
import LearnCore

/// What gets saved for a checkpoint.
public struct CheckpointProgress: Codable, Equatable, Sendable {
    /// The learner's code; without it, the starter code applies.
    public var code: String?
    /// The last version of `code` that passed all tests. It is what goes into the lab in My pieces,
    /// not what's in the editor: working on the piece doesn't break the lab halfway, and the new
    /// version only goes in once it passes again.
    public var passingCode: String?
    /// Passed all tests at some point. Counts toward the course progress and never goes back.
    public var solved = false
    public var passed = 0
    public var total = 0
    public var hintsShown = 0
    public var sawSolution = false

    public init() {}

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decodeIfPresent(String.self, forKey: .code)
        passingCode = try c.decodeIfPresent(String.self, forKey: .passingCode)
        solved = try c.decodeIfPresent(Bool.self, forKey: .solved) ?? false
        passed = try c.decodeIfPresent(Int.self, forKey: .passed) ?? 0
        total = try c.decodeIfPresent(Int.self, forKey: .total) ?? 0
        hintsShown = try c.decodeIfPresent(Int.self, forKey: .hintsShown) ?? 0
        sawSolution = try c.decodeIfPresent(Bool.self, forKey: .sawSolution) ?? false
    }

    /// Records a test run over `code`. Passing everything solves the piece and makes this code the
    /// lab's; failing only changes the count.
    public mutating func record(run code: String, passed: Int, total: Int, allPassed: Bool) {
        self.passed = passed
        self.total = total
        guard allPassed else { return }
        solved = true
        passingCode = code
    }

    /// Progress saved before `passingCode` existed: the piece was solved, but it's unknown whether
    /// the current code still passes. The course runs the tests on it once (`confirmSolvedPieces`);
    /// meanwhile, and if it doesn't pass, the lab uses the reference piece.
    public var needsPassingCheck: Bool { solved && passingCode == nil && code != nil }
}

extension Checkpoint {
    /// The learner's piece that goes into the lab in place of the reference one, if there's one that passed.
    public func minePiece(_ saved: CheckpointProgress) -> MinePiece? {
        saved.passingCode.map { MinePiece(file: SourceFile(name: id, code: $0), names: pieces, title: title) }
    }
}

/// A piece course's progress file: the checkpoints, the readings read to the end and the last
/// screen. What the course keeps of its own (the network with the learner's pieces, the challenges
/// beaten) goes in `extras`, with its keys at the same level as the others: the file is the same as
/// before the mechanics left TCP, and a key the app doesn't know comes back intact on save.
public struct PieceState: Codable, Equatable, Sendable {
    public var checkpoints: [String: CheckpointProgress] = [:]
    public var lastRoute: String?
    public var readings: Set<String> = []
    public var extras: [String: JSONValue]

    public init(extras: [String: JSONValue] = [:]) {
        self.extras = extras
    }

    private enum Key: String, CodingKey, CaseIterable {
        case checkpoints, lastRoute, readings
    }

    private struct ExtraKey: CodingKey {
        let stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    /// Whatever is missing in the file keeps the initial value: progress from older versions still counts.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        checkpoints = try c.decodeIfPresent([String: CheckpointProgress].self, forKey: .checkpoints) ?? [:]
        lastRoute = try c.decodeIfPresent(String.self, forKey: .lastRoute)
        readings = try c.decodeIfPresent(Set<String>.self, forKey: .readings) ?? []
        let all = try decoder.container(keyedBy: ExtraKey.self)
        let known = Set(Key.allCases.map(\.rawValue))
        extras = try all.allKeys.filter { !known.contains($0.stringValue) }.reduce(into: [:]) { extras, key in
            extras[key.stringValue] = try all.decode(JSONValue.self, forKey: key)
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(checkpoints, forKey: .checkpoints)
        try c.encodeIfPresent(lastRoute, forKey: .lastRoute)
        // Sorted: a Set comes out in a different order on each run, and the file would change for nothing.
        try c.encode(readings.sorted(), forKey: .readings)
        var all = encoder.container(keyedBy: ExtraKey.self)
        for (key, value) in extras { try all.encode(value, forKey: ExtraKey(stringValue: key)) }
    }
}

extension PieceState: BilingualProgress {
    public func hasCode(_ id: String) -> Bool { checkpoints[id]?.code != nil }

    public var shared: SharedProgress {
        get {
            SharedProgress(items: checkpoints.mapValues {
                .init(solved: $0.solved, hintsShown: $0.hintsShown, sawSolution: $0.sawSolution)
            }, read: readings)
        }
        set {
            for id in Set(checkpoints.keys).union(newValue.items.keys) {
                let new = newValue.items[id] ?? .init()
                var entry = checkpoints[id] ?? CheckpointProgress()
                // Reset in the other language: the test count here starts over too.
                if entry.solved, !new.solved { (entry.passed, entry.total) = (0, 0) }
                entry.solved = new.solved
                entry.hintsShown = new.hintsShown
                entry.sawSolution = new.sawSolution
                checkpoints[id] = entry
            }
            readings = newValue.read
        }
    }
}
