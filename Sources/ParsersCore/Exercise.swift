import Foundation
import LearnCore

/// A test case: `parse(input)` must return `output`, or just accept the input, or reject it with
/// `ParseError` (at position `pos`, when given).
public struct ExerciseTest: Codable, Hashable, Sendable {
    public let input: String
    public let output: JSONValue?
    public let reject: Bool
    public let pos: Int?
    /// The expected output formatted by the playground's `__fmt`, on one line and indented.
    public let expectedShort: String?
    public let expectedPretty: String?

    enum CodingKeys: String, CodingKey {
        case input = "in", output = "out", reject, pos, expectedShort = "outShort", expectedPretty = "outPretty"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        input = try c.decode(String.self, forKey: .input)
        // `out: null` is a real expected output; only the absence of the key means "just accept".
        output = c.contains(.output) ? try c.decode(JSONValue.self, forKey: .output) : nil
        reject = try c.decodeIfPresent(Bool.self, forKey: .reject) ?? false
        pos = try c.decodeIfPresent(Int.self, forKey: .pos)
        expectedShort = try c.decodeIfPresent(String.self, forKey: .expectedShort)
        expectedPretty = try c.decodeIfPresent(String.self, forKey: .expectedPretty)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(input, forKey: .input)
        if let output { try c.encode(output, forKey: .output) }
        if reject { try c.encode(true, forKey: .reject) }
        try c.encodeIfPresent(pos, forKey: .pos)
    }

    public enum Kind: Sendable { case value, accept, reject }

    public var kind: Kind {
        if reject { return .reject }
        return output == nil ? .accept : .value
    }
}

public struct ExerciseLink: Hashable, Sendable {
    public let title: String
    public let url: URL
    public let note: String
}

/// A row of the "What to return" table: the input and what `parse` returns for it, as the
/// playground writes the value.
public struct ExerciseExample: Hashable, Sendable {
    public let input: String
    public let output: String
    public let note: String?

    /// The tree, when the output is an S-expression.
    public var tree: GuideTree? { SExpression.tree(output) }
}

public struct Exercise: Identifiable, Hashable, Sendable {
    public let id: String
    public let module: Int
    public let title: String
    public let concept: String
    public let tags: [String]
    /// HTML (only code, p, b, i, pre, ul and li).
    public let summary: String
    public let grammar: String
    public let returns: String
    public let examples: [ExerciseExample]
    public let theory: String
    public let hints: [String]
    public let sample: String
    public let starter: String
    public let solution: String
    public let tests: [ExerciseTest]
    public let level: Int
    public let world: String?
    public let links: [ExerciseLink]
    /// Code that runs before the learner's code (outside the factory).
    public let prelude: String?
    /// Code that runs inside the factory, before the learner's code.
    public let factoryPrelude: String?
    /// Extra type declarations for the editor.
    public let declarations: String?
    /// Field of the result with the error positions to mark in the input.
    public let marksField: String?
}

extension Exercise: Decodable {
    enum CodingKeys: String, CodingKey {
        case id, mod, title, concept, tags, summary, grammar, returns, exemplos, theory, hints, sample
        case starter, solution, tests, nivel, mundo, links, prelude, fprelude, dts, marksField
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        module = try c.decode(Int.self, forKey: .mod)
        title = try c.decode(String.self, forKey: .title)
        concept = try c.decode(String.self, forKey: .concept)
        tags = try c.decode([String].self, forKey: .tags)
        summary = try c.decode(String.self, forKey: .summary)
        grammar = try c.decode(String.self, forKey: .grammar)
        returns = try c.decode(String.self, forKey: .returns)
        examples = try (c.decodeIfPresent([[String]].self, forKey: .exemplos) ?? []).map { row in
            guard row.count == 2 || row.count == 3 else {
                throw DecodingError.dataCorruptedError(forKey: .exemplos, in: c, debugDescription: "\(row)")
            }
            return ExerciseExample(input: row[0], output: row[1], note: row.count == 3 ? row[2] : nil)
        }
        theory = try c.decode(String.self, forKey: .theory)
        hints = try c.decode([String].self, forKey: .hints)
        sample = try c.decode(String.self, forKey: .sample)
        starter = try c.decode(String.self, forKey: .starter)
        solution = try c.decode(String.self, forKey: .solution)
        tests = try c.decode([ExerciseTest].self, forKey: .tests)
        level = try c.decode(Int.self, forKey: .nivel)
        world = try c.decodeIfPresent(String.self, forKey: .mundo)
        let rawLinks = try c.decodeIfPresent([[String]].self, forKey: .links) ?? []
        links = rawLinks.compactMap { l in
            guard l.count == 3, let url = URL(string: l[1]) else { return nil }
            return ExerciseLink(title: l[0], url: url, note: l[2])
        }
        prelude = try c.decodeIfPresent(String.self, forKey: .prelude)
        factoryPrelude = try c.decodeIfPresent(String.self, forKey: .fprelude)
        declarations = try c.decodeIfPresent(String.self, forKey: .dts)
        marksField = try c.decodeIfPresent(String.self, forKey: .marksField)
    }
}

/// A row of the "from EBNF to code" table.
public struct ReferenceRow: Hashable, Sendable {
    public let name: String
    public let ebnf: String
    public let code: String
    public let note: String
}

public struct ExerciseBook: Sendable {
    public let modules: [String]
    public let reference: [ReferenceRow]
    public let exercises: [Exercise]

    public func exercise(id: String) -> Exercise? { exercises.first { $0.id == id } }

    public func previous(before id: String) -> Exercise? { neighbor(of: id, -1) }
    public func next(after id: String) -> Exercise? { neighbor(of: id, 1) }

    private func neighbor(of id: String, _ offset: Int) -> Exercise? {
        guard let i = exercises.firstIndex(where: { $0.id == id }), exercises.indices.contains(i + offset) else { return nil }
        return exercises[i + offset]
    }

    public func exercises(inModule module: Int) -> [Exercise] {
        exercises.filter { $0.module == module }
    }

    public static func load(from resources: URL) throws -> ExerciseBook {
        let data = try Data(contentsOf: resources.appendingPathComponent("exercises.json"))
        let raw = try JSONDecoder().decode(Raw.self, from: data)
        let rows = raw.reference.compactMap { r in
            r.count == 4 ? ReferenceRow(name: r[0], ebnf: r[1], code: r[2], note: r[3]) : nil
        }
        return ExerciseBook(modules: raw.modules, reference: rows, exercises: raw.exercises)
    }

    /// The exercises in order, with only the id and title, without decoding the rest of the file.
    public static func items(from resources: URL) throws -> [CourseItem] {
        try JSONDecoder().decode(Items.self, from: Data(contentsOf: resources.appendingPathComponent("exercises.json"))).exercises
    }

    private struct Items: Decodable {
        let exercises: [CourseItem]
    }

    private struct Raw: Decodable {
        let modules: [String]
        let reference: [[String]]
        let exercises: [Exercise]
    }
}
