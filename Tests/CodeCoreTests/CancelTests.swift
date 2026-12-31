import Foundation
import Testing
@testable import CodeCore

/// The Playground's Stop cancels the run's task: its process dies right away, keeping what it had
/// already printed, and the others carry on.
@Suite struct CancelTests {
    private let bash = URL(fileURLWithPath: "/bin/bash")

    @Test(.timeLimit(.minutes(1))) func cancellingKillsOnlyThatProcess() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("cancel-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: file) }
        let bash = bash
        let other = Task { try await ProcessRunner.run(bash, arguments: ["-c", "sleep 2; echo fim"], timeout: .seconds(30)) }
        let stopped = Task {
            // Ignores SIGTERM and leaves a child behind: SIGKILL to the group takes both.
            try await ProcessRunner.run(bash, arguments: ["-c", "trap '' TERM; echo oi; touch '\(file.path)'; sleep 40 & wait; sleep 40"], timeout: .seconds(50))
        }
        while !FileManager.default.fileExists(atPath: file.path) { try await Task.sleep(for: .milliseconds(10)) }
        stopped.cancel()
        let result = try await stopped.value
        #expect(result.duration < .seconds(30))
        #expect(result.stdout == "oi\n")
        #expect(!result.timedOut && !result.truncated)
        #expect(try await other.value.stdout == "fim\n")
    }

    @Test(.timeLimit(.minutes(1))) func cancelledBeforeStartingRunsNothing() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("cancel-\(UUID().uuidString)")
        let bash = bash
        let task = Task {
            while !Task.isCancelled { await Task.yield() }
            return try await ProcessRunner.run(bash, arguments: ["-c", "touch '\(file.path)'"])
        }
        task.cancel()
        #expect(try await task.value.succeeded == false)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    /// Canceling near the end, many times: the run always finishes.
    @Test(.timeLimit(.minutes(1))) func cancellingAsItEndsStillFinishes() async throws {
        let bash = bash
        for i in 0..<60 {
            let task = Task { try await ProcessRunner.run(bash, arguments: ["-c", "exit 0"]) }
            try await Task.sleep(for: .microseconds(i * 150))
            task.cancel()
            let status = try await task.value.status
            #expect(status == 0 || status == 128 + SIGKILL)
        }
    }
}
