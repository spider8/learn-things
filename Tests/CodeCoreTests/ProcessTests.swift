import Foundation
import Testing
import CodeCore

private let bash = "/bin/bash"
private let environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": "/tmp", "LANG": "en_US.UTF-8"]

@Suite struct Processes {
    @Test func runsWithInputAndStatus() async throws {
        let result = try await ProcessRunner.run(bash, arguments: ["-c", "tr a-z A-Z; exit 3"],
                                                 environment: environment, stdin: "oi\n")
        #expect(result.stdout == "OI\n")
        #expect(result.status == 3)
        #expect(!result.timedOut)
    }

    /// The deadline kills the whole group: the `sleep` inside the pipeline doesn't hold up the run.
    /// The time limits here are far from what's measured and close to the 30 s of the `sleep`: the
    /// bug waits out the whole `sleep`, and a loaded machine delays the run by seconds, not tens of
    /// seconds.
    @Test(.timeLimit(.minutes(1))) func timeoutKillsTheWholeGroup() async throws {
        let clock = ContinuousClock()
        let start = clock.now
        let result = try await ProcessRunner.run(bash, arguments: ["-c", "sleep 30 | cat; echo nunca"],
                                                 environment: environment,
                                                 timeout: .milliseconds(500))
        #expect(result.timedOut)
        #expect(clock.now - start < .seconds(15))
        #expect(!result.stdout.contains("nunca"))
    }

    /// A process left in the background doesn't hold the pipes after the script ends.
    @Test(.timeLimit(.minutes(1))) func backgroundChildDoesNotHoldTheRun() async throws {
        let clock = ContinuousClock()
        let start = clock.now
        let result = try await ProcessRunner.run(bash, arguments: ["-c", "sleep 30 & echo pronto"],
                                                 environment: environment)
        #expect(result.stdout == "pronto\n")
        #expect(clock.now - start < .seconds(15))
    }

    @Test func outputLimitStopsEndlessPrinting() async throws {
        let result = try await ProcessRunner.run(bash, arguments: ["-c", "yes"],
                                                 environment: environment,
                                                 outputLimit: 10_000)
        #expect(result.truncated)
        #expect(!result.timedOut && !result.succeeded)
        #expect(result.stdout.utf8.count == 10_000)
        #expect(result.duration < .seconds(5))
    }

    /// With `set -m`, bash puts each background command in a group of its own, and the signal to
    /// the script's group doesn't reach it: a loop there stayed alive, printing, after the run.
    @Test(.timeLimit(.minutes(1)), arguments: ["sleep 60", "while true; do echo oi; done"])
    func jobControlDoesNotLeaveChildrenBehind(_ job: String) async throws {
        let result = try await ProcessRunner.run(bash, arguments: ["-c", "set -m; { \(job); } & echo $!"],
                                                 environment: environment, outputLimit: 10_000)
        let line = try #require(result.stdout.split(separator: "\n").first { $0 != "oi" })
        let child = try #require(pid_t(line))
        defer { kill(-child, SIGKILL) }
        try await Task.sleep(for: .milliseconds(300))
        #expect(kill(child, 0) == -1, "o processo \(child) continua vivo")
    }
}

@Suite struct ProcessOutput {
    /// The last line the process writes before exiting is the one that says `test ... ok` or `---
    /// PASS`: if it gets lost while reading the pipe, a test that passed shows up as a failure.
    @Test func keepsTheLastLine() async throws {
        let sh = URL(fileURLWithPath: "/bin/sh")
        try await withThrowingTaskGroup(of: String.self) { group in
            for i in 0..<300 {
                group.addTask {
                    let result = try await ProcessRunner.run(sh, arguments: ["-c", "echo inicio; echo fim \(i)"])
                    return result.stdout == "inicio\nfim \(i)\n" ? "" : result.stdout
                }
            }
            for try await lost in group {
                #expect(lost.isEmpty, "incomplete output: \(lost.debugDescription)")
            }
        }
    }

    /// A grandchild holding the pipe doesn't keep the run going past the limit.
    @Test func doesNotWaitForGrandchildren() async throws {
        let result = try await ProcessRunner.run(URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", "sleep 30 & echo pronto"])
        #expect(result.stdout == "pronto\n")
        #expect(result.duration < .seconds(15))
    }
}
