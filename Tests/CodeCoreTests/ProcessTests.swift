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

    /// O prazo mata o grupo inteiro: o `sleep` de dentro do pipeline não segura a rodada. Os limites de tempo daqui
    /// ficam longe do que se mede e perto dos 30 s do `sleep`: o defeito espera o `sleep` inteiro, e uma máquina
    /// carregada atrasa a rodada em segundos, não em dezenas.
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

    /// Um processo deixado em segundo plano não prende os pipes depois que o script acaba.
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

    /// Com `set -m`, o bash põe cada comando em segundo plano num grupo só dele, e o sinal para o grupo do script não
    /// o alcança: um laço ali ficava vivo, imprimindo, depois da rodada.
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
    /// A última linha que o processo escreve antes de sair é a que diz `test ... ok` ou `--- PASS`: se ela se perde
    /// na leitura do pipe, um teste que passou aparece como falha.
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
                #expect(lost.isEmpty, "saída incompleta: \(lost.debugDescription)")
            }
        }
    }

    /// Um neto que segura o pipe não prende a rodada além do limite.
    @Test func doesNotWaitForGrandchildren() async throws {
        let result = try await ProcessRunner.run(URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", "sleep 30 & echo pronto"])
        #expect(result.stdout == "pronto\n")
        #expect(result.duration < .seconds(15))
    }
}
