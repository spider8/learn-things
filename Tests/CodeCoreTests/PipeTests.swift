import Darwin
import Foundation
import Testing
@testable import CodeCore

@Suite struct Pipes {
    /// The second pipe fails: the first, which did open, gets closed, and the error is the one from `pipe`.
    @Test func aFailedPipeClosesTheOnesAlreadyOpen() throws {
        var opened: [Int32] = []
        var closed: [Int32] = []
        let failing = { (fds: inout [Int32]) -> Int32 in
            guard opened.isEmpty else {
                errno = EMFILE
                return -1
            }
            let status = pipe(&fds)
            opened = fds
            return status
        }
        #expect {
            _ = try ProcessRunner.openPipes(withInput: true, pipe: failing, close: { closed.append($0); return close($0) })
        } throws: { error in
            guard case ProcessRunner.SpawnError.failed(let code) = error else { return false }
            return code == EMFILE
        }
        #expect(opened.count == 2)
        #expect(closed.sorted() == opened.sorted())
    }

    /// Whoever shows `localizedDescription` shows the reason, not the type's name.
    @Test func aSpawnErrorSaysWhy() {
        let error: any Error = ProcessRunner.SpawnError.failed(EACCES)
        #expect(error.localizedDescription == "Permission denied")
    }

    @Test func withoutInputTheInputPipeStaysUnopened() throws {
        let (input, output, errors) = try ProcessRunner.openPipes(withInput: false)
        defer { (output + errors).forEach { close($0) } }
        #expect(input == [-1, -1])
        #expect(output.allSatisfy { $0 >= 0 } && errors.allSatisfy { $0 >= 0 })
    }
}
