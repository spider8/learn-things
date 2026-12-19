import Observation
import LearnCore
import LearnUI
import SwiftUI
import PieceCore
import TCPCore

/// State for the HTTP Client: which request ana sends to web, and what came back through the
/// pocket network. Shares the Reference / My pieces switch with the network lab.
@MainActor
@Observable
final class HTTPLab {
    /// "Your request" starts as a request the course server answers with 500.
    static let defaultCustomRequest = "GET /myproblem HTTP/1.1\r\nHost: 192.168.7.10\r\nUser-Agent: ana/1.0\r\n\r\n"

    struct Exchange {
        let scenario: NetworkLab.Scenario
        let simulation: Simulation
        let request: HTTPMessage
        let response: HTTPMessage
        let raw: HTTPExchange
    }

    private let runner: NetworkRunner
    private let lab: NetworkLab
    private(set) var language: AppLanguage
    private(set) var scenario: NetworkLab.Scenario = .httpGet
    /// "Your request" as typed: Return is a line break, sent as CRLF.
    var draft = HTTPLab.typed(HTTPLab.defaultCustomRequest)
    private(set) var exchange: Exchange?
    /// Why the last run produced no exchange: compile error, infinite loop, engine failure.
    private(set) var problem: String?
    /// The student's pieces behind the exchange or problem on screen (empty: reference only).
    private(set) var sentFiles: [SourceFile]?
    private(set) var running = false

    init(runner: NetworkRunner, lab: NetworkLab, language: AppLanguage, launch: LaunchOptions) {
        self.runner = runner
        self.lab = lab
        self.language = language
        // `-scenario http-chunked` opens the client on that request.
        if let name = launch.scenario,
           let scenario = NetworkLab.Scenario(rawValue: name), scenario.isHTTP {
            self.scenario = scenario
        }
    }

    /// What goes on the wire for the draft: every line break becomes CRLF.
    var wireRequest: String {
        draft.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\n", with: "\r\n")
    }

    static func typed(_ wire: String) -> String {
        wire.replacingOccurrences(of: "\r\n", with: "\n")
    }

    /// What's on screen came from pieces that have since changed (edited, reset, or the switch
    /// flipped), so "Who served it" would no longer describe it.
    var isStale: Bool {
        sentFiles.map { $0 != lab.files } ?? false
    }

    func choose(_ next: NetworkLab.Scenario) {
        guard next != scenario else { return }
        scenario = next
        clear()
        if next != .httpCustom { Task { await send() } }
    }

    func send() async {
        let scenario = self.scenario
        let request = wireRequest
        let files = lab.files
        running = true
        defer { running = false }
        let outcome = await runner.run(scenario: scenario.rawValue, files: files, language: language,
                                       request: scenario == .httpCustom ? request : nil)
        // A newer request started while this one ran: only the latest updates the screen.
        guard scenario == self.scenario else { return }
        sentFiles = files
        switch outcome {
        case .finished(let simulation):
            guard let raw = simulation.flows.first?.http else {
                problem = language.t("The run returned no HTTP exchange.", "A execução não devolveu uma conversa HTTP.")
                exchange = nil
                return
            }
            let request = HTTPMessage.parse(raw.request)
            exchange = Exchange(
                scenario: scenario, simulation: simulation,
                request: request, response: HTTPMessage.parse(raw.response, answering: request.method),
                raw: raw
            )
            problem = nil
        case .compileFailed(let error):
            exchange = nil
            let place = error.line.map { language.t("\(error.file).ts, line \($0)", "\(error.file).ts, linha \($0)") } ?? "\(error.file).ts"
            problem = "\(place): \(error.message)"
        case .timeout:
            exchange = nil
            problem = language.t(
                "The run exceeded \(Int(NetworkRunner.timeLimit)) s. Probable infinite loop in one of your pieces.",
                "A execução passou de \(Int(NetworkRunner.timeLimit)) s. Provável laço infinito numa peça."
            )
        case .failed(let message):
            exchange = nil
            problem = message
        }
    }

    /// Opens the same request in the Pocket Network, to follow it frame by frame.
    func showInNetwork() {
        lab.customRequest = wireRequest
        lab.choose(scenario)
    }

    func reload(language: AppLanguage) {
        self.language = language
        clear()
        Task { await send() }
    }

    /// After "Reset Progress…": the last answer may have come from pieces that no longer exist.
    func forget() {
        clear()
        draft = Self.typed(Self.defaultCustomRequest)
    }

    private func clear() {
        exchange = nil
        problem = nil
        sentFiles = nil
    }
}
