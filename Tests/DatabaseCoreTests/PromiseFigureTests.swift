import Foundation
import Testing
@testable import DatabaseUI

/// The whole file is a JSON, and what is left of it after the crash isn't.
@Test func theCutFileIsNotJSON() throws {
    let whole = try JSONSerialization.jsonObject(with: Data(AccountsFile.whole.utf8)) as? [String: Int]
    #expect(whole == ["ana": 100, "bia": 50, "leo": 70])
    #expect(AccountsFile.lines(ana: 90).joined(separator: "\n").hasPrefix(AccountsFile.cut.joined(separator: "\n")))
    #expect(throws: (any Error).self) { try JSONSerialization.jsonObject(with: Data(AccountsFile.cut.joined(separator: "\n").utf8)) }
}
