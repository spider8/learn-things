import Foundation
import LearnCore
import Testing
@testable import DatabaseUI

/// The tree figure links each page to its parent. The test picture doesn't say whose child a node
/// is: that comes from counting keys, and a tree where the count doesn't add up gets no lines
/// instead of made-up ones.
struct TreePictureTests {
    private func parents(_ json: String) throws -> [[Int?]] {
        let value = try JSONDecoder().decode(JSONValue.self, from: Data(json.utf8))
        return try #require(TreeBox.levels(value)).map { $0.map(\.parent) }
    }

    @Test func childrenFollowTheKeysOfEachParent() throws {
        #expect(try parents("""
        {"levels": [[{"page": 1, "keys": ["9"]}],
                    [{"page": 2, "keys": ["3"]}, {"page": 3, "keys": ["12", "15"]}],
                    [{"page": 4, "leaf": true}, {"page": 5, "leaf": true}, {"page": 6, "leaf": true}, {"page": 7, "leaf": true}, {"page": 8, "leaf": true}]]}
        """) == [[nil], [1, 1], [2, 2, 3, 3, 3]])
    }

    @Test func aTreeThatDoesNotAddUpHasNoLinks() throws {
        #expect(try parents("""
        {"levels": [[{"page": 1, "keys": ["9"]}], [{"page": 2, "leaf": true}, {"page": 3, "leaf": true}, {"page": 4, "leaf": true}]]}
        """) == [[nil], [nil, nil, nil]])
    }
}
