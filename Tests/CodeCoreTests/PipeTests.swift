import Darwin
import Foundation
import Testing
@testable import CodeCore

@Suite struct Pipes {
    /// O segundo pipe falha: o primeiro, que abriu, é fechado, e o erro é o do `pipe`.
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

    /// Quem mostra o `localizedDescription` mostra o motivo, e não o nome do tipo.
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
