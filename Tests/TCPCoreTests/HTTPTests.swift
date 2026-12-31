import Foundation
import Testing
@testable import TCPCore
import PieceCore
import LearnCore

/// The "HTTP from scratch" part: the book, the pocket network scenarios and the client's response reader.

private let resources = StackSources.resourceDirectory
private let sources = try! StackSources.load(from: resources)
private let runner = NetworkRunner(sources: sources)
private let books = Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map {
    ($0, try! CheckpointBook.load(from: resources, sources: sources, part: .http, language: $0))
})

private let scenarios = ["http-get", "http-post", "http-errors", "http-chunked", "http-binary", "http-long", "http-bad", "http-custom"]

private func exchange(_ scenario: String, files: [SourceFile] = [], language: AppLanguage = .en, request: String? = nil) async throws -> HTTPExchange {
    guard case .finished(let sim) = await runner.run(scenario: scenario, files: files, language: language, request: request) else {
        throw HTTPTestError.didNotFinish(scenario)
    }
    #expect(sim.status == .ok, "\(scenario): \(sim.flows)")
    #expect(sim.crash == nil, "\(scenario): \(String(describing: sim.crash))")
    let flow = try #require(sim.flows.first)
    #expect(flow.intact && flow.closed, "\(scenario)")
    return try #require(flow.http)
}

private enum HTTPTestError: Error {
    case didNotFinish(String)
}

/// Only one checkpoint's part of the reference solution, as the learner would write it.
private func piece(_ id: String, _ change: (String) -> String) throws -> SourceFile {
    let checkpoint = try #require(books[.en]?.checkpoint(id: id))
    let code = change(checkpoint.solution)
    try #require(code != checkpoint.solution, "the solution of \(id) changed: adjust the test")
    return SourceFile(name: id, code: code)
}

@Test(arguments: AppLanguage.allCases)
func httpBookLoadsInOrder(language: AppLanguage) throws {
    let book = try #require(books[language])
    #expect(book.checkpoints.map(\.id) == ["requestline", "headers", "request", "response", "chunked", "server", "persistent"])
    #expect(book.checkpoints.map(\.number) == Array(1...7))
    for checkpoint in book.checkpoints {
        #expect(checkpoint.part == Part.http.rawValue)
        #expect(checkpoint.badge == "HTTP \(checkpoint.number)")
        #expect(!checkpoint.solution.isEmpty)
        #expect(!checkpoint.solution.contains("---------- Checkpoint"))
        #expect(!checkpoint.solution.contains("__useHTTP"))
    }
    let chapters = try Reading.loadAll(from: resources, part: .http, language: language)
    #expect(chapters.map(\.id) == ["http-intro", "http-fluxo", "http-mensagem", "http-respostas", "http-cache", "http-alem", "http-tls"])
}

@Test(arguments: scenarios)
func referenceServerAnswersEveryScenario(scenario: String) async throws {
    let http = try await exchange(scenario)
    #expect(http.response == http.served)
    let message = HTTPMessage.parse(http.response)
    #expect(message.problem == nil, "\(scenario): \(String(describing: message.problem))")
    let expected = [
        "http-get": 200, "http-post": 200, "http-errors": 400, "http-chunked": 200,
        "http-binary": 200, "http-long": 200, "http-bad": 400, "http-custom": 200,
    ]
    #expect(message.statusCode == expected[scenario])
}

@Test func postEchoesTheBodyByteForByte() async throws {
    let http = try await exchange("http-post")
    let request = HTTPMessage.parse(http.request)
    let response = HTTPMessage.parse(http.response)
    #expect(request.problem == nil)
    #expect(!request.body.isEmpty)
    #expect(response.body == request.body)
    #expect(response.field("content-length") == String(request.body.utf8.count))
}

@Test func chunkedResponseCarriesItsTrailer() async throws {
    let message = HTTPMessage.parse(try await exchange("http-chunked").response)
    #expect(message.isChunked)
    #expect(message.field("Content-Length") == nil)
    let chunks = try #require(message.chunks)
    #expect(chunks.count == 5)
    #expect(message.trailers.map { $0.name.lowercased() } == ["x-content-length"])
    #expect(message.trailers.first?.value == String(message.body.count))
}

@Test func binaryBodyArrivesAsAPNG() async throws {
    let message = HTTPMessage.parse(try await exchange("http-binary").response)
    #expect(message.field("content-type") == "image/png")
    #expect(message.bodyData.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]))
    #expect(message.bodyData.count == Int(message.field("content-length") ?? ""))
}

@Test func longPageSurvivesALostSegment() async throws {
    guard case .finished(let sim) = await runner.run(scenario: "http-long") else {
        Issue.record("did not finish")
        return
    }
    #expect(sim.events.contains { $0.kind == .drop })
    let http = try #require(sim.flows.first?.http)
    #expect(http.response == http.served)
    #expect(http.response.count > 6000)
}

@Test func customRequestReachesTheServer() async throws {
    let http = try await exchange("http-custom", request: "GET /crash HTTP/1.1\r\nHost: web\r\n\r\n")
    #expect(http.request.hasPrefix("GET /crash"))
    #expect(HTTPMessage.parse(http.response).statusCode == 500)
}

/// What is typed in "Seu pedido" goes as UTF-8: Content-Length counts bytes, not letters.
@Test(arguments: [("olá", 4), ("€ 🙂", 8), ("a\nb", 4)])
func typedTextGoesOutAsUTF8(body: String, bytes: Int) async throws {
    let request = HTTPMessage.wire(typed: "POST /echo HTTP/1.1\nHost: web\nContent-Length: \(bytes)\n\n\(body)")
    #expect(request.unicodeScalars.allSatisfy { $0.value < 256 })
    let http = try await exchange("http-custom", request: request)
    #expect(HTTPMessage.parse(http.request).problem == nil)
    let response = HTTPMessage.parse(http.response)
    #expect(response.statusCode == 200)
    #expect(response.bodyText == body.replacingOccurrences(of: "\n", with: "\r\n"))
}

/// HEAD gets the status and fields GET would get, Content-Length included, and not one body byte
/// (RFC 9110, 9.3.2): on the home page, on a resource that doesn't exist and on the streaming
/// route.
@Test(arguments: AppLanguage.allCases)
func headGetsTheFieldsOfGetWithoutTheBody(language: AppLanguage) async throws {
    for path in ["/", "/nothing-here", "/stream/5"] {
        let get = try await exchange("http-custom", language: language, request: "GET \(path) HTTP/1.1\r\nHost: web\r\n\r\n")
        let head = try await exchange("http-custom", language: language, request: "HEAD \(path) HTTP/1.1\r\nHost: web\r\n\r\n")
        let blank = try #require(head.response.range(of: "\r\n\r\n"))
        #expect(head.response[blank.upperBound...].isEmpty, "\(path) [\(language.rawValue)]")

        let fromGet = HTTPMessage.parse(get.response)
        let fromHead = HTTPMessage.parse(head.response, answering: "HEAD")
        #expect(fromHead.problem == nil, "\(path) [\(language.rawValue)]: \(String(describing: fromHead.problem))")
        #expect(fromHead.statusCode == fromGet.statusCode)
        #expect(fromHead.fields == fromGet.fields)
        #expect(fromHead.body.isEmpty && fromHead.chunks == nil && fromHead.trailers.isEmpty)
    }
}

/// "My pieces": the solutions go in as the learner's files, in both languages.
@Test(arguments: scenarios)
func networkRunsWithEveryHTTPSolutionAsStudentFiles(scenario: String) async throws {
    for language in AppLanguage.allCases {
        let files = try #require(books[language]).checkpoints.map { SourceFile(name: $0.id, code: $0.solution) }
        let mine = try await exchange(scenario, files: files, language: language)
        let reference = try await exchange(scenario, language: language)
        #expect(mine.response == reference.response, "\(scenario) [\(language.rawValue)]")
    }
}

/// The learner's piece is the one that runs, even when another piece calls it by name.
@Test func studentPiecesReplaceTheReferenceOnesInsideTheServer() async throws {
    let writer = try piece("response") { $0.replacingOccurrences(of: "200: 'OK'", with: "200: 'Okay'") }
    let okay = try await exchange("http-get", files: [writer])
    #expect(okay.response.hasPrefix("HTTP/1.1 200 Okay\r\n"))

    // HTTPConnection (the reference one) calls parseRequestLine by name: a lax version accepts the
    // malformed request, which then lands on 404 instead of 400.
    let lax = try piece("requestline") {
        $0.replacingOccurrences(of: "if (!/^[A-Z]+$/.test(method))", with: "if (false)")
            .replacingOccurrences(of: "if (version !== 'HTTP/1.1')", with: "if (false)")
    }
    let bad = try await exchange("http-bad", files: [lax])
    #expect(HTTPMessage.parse(bad.response).statusCode == 404)
}

@Test func brokenStudentServerShowsUpAsABrokenExchange() async throws {
    let silent = try piece("server") { $0.replacingOccurrences(of: "this.handler(this.parser.request(), w);", with: "") }
    guard case .finished(let sim) = await runner.run(scenario: "http-get", files: [silent]) else {
        Issue.record("did not finish")
        return
    }
    let flow = try #require(sim.flows.first)
    let http = try #require(flow.http)
    #expect(http.response.isEmpty)
    #expect(!flow.intact)
    #expect(HTTPMessage.parse(http.response).problem == .empty)
}

/// An incomplete request gets nothing back, and the screen says what web is still waiting for.
@Test(arguments: [
    ("POST /echo HTTP/1.1\nHost: web\nContent-Length: 10\n\nabc", "7 bytes"),
    ("GET / HTTP/1.1\nHost: web\n", "linha vazia"),
    ("", "linha de pedido"),
])
func unansweredRequestSaysWhatIsMissing(typed: String, missing: String) async throws {
    guard case .finished(let sim) = await runner.run(scenario: "http-custom", request: HTTPMessage.wire(typed: typed)) else {
        throw HTTPTestError.didNotFinish("http-custom")
    }
    let http = try #require(sim.flows.first?.http)
    #expect(http.response.isEmpty)
    let text = try #require(HTTPMessage.parse(http.request).missingPart(language: .pt))
    #expect(text.contains(missing), "\(text)")
}

/// What the 400 and the 200 don't say on their own: a body longer than announced, and the /stream limit.
@Test func theAnswerExplainsARefusalAndALimit() async throws {
    func remark(_ typed: String) async throws -> (HTTPMessage, String?) {
        let http = try await exchange("http-custom", request: HTTPMessage.wire(typed: typed))
        let response = HTTPMessage.parse(http.response)
        return (response, HTTPMessage.parse(http.request).remark(on: response, language: .pt))
    }
    let long = try await remark("POST /echo HTTP/1.1\nHost: web\nContent-Length: 5\n\nação")
    #expect(long.0.statusCode == 400)
    #expect(long.1?.contains("diz 5 e o corpo tem 6 bytes") == true)

    let many = try await remark("GET /stream/500 HTTP/1.1\nHost: web\n\n")
    #expect(many.0.chunks?.count == HTTPMessage.streamLimit)
    #expect(many.1?.contains("no máximo 50") == true)
    #expect(try await remark("GET /stream/50 HTTP/1.1\nHost: web\n\n").1 == nil)
}

@Test func wholeRequestHasNothingMissing() {
    let request = HTTPMessage.wire(typed: "POST /echo HTTP/1.1\nHost: web\nContent-Length: 3\n\nabc")
    #expect(HTTPMessage.parse(request).missingPart(language: .en) == nil)
}

@Test func messageParserReadsFieldsAndBody() {
    let message = HTTPMessage.parse("HTTP/1.1 404 Not Found\r\nContent-Length: 9\r\ncontent-type: text/plain\r\n\r\nNot Found")
    #expect(message.startLine == "HTTP/1.1 404 Not Found")
    #expect(message.statusCode == 404)
    #expect(message.reason == "Not Found")
    #expect(message.field("Content-Type") == "text/plain")
    #expect(message.body == "Not Found")
    #expect(message.problem == nil)
}

@Test func messageParserReportsWhatIsMissing() {
    #expect(HTTPMessage.parse("").problem == .empty)
    #expect(HTTPMessage.parse("HTTP/1.1 200 OK\r\nContent-Length: 5\r\n").problem == .noEndOfHeaders)
    #expect(HTTPMessage.parse("HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\nabc").problem == .shortBody(expected: 5, got: 3))
    #expect(HTTPMessage.parse("HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nabc").problem == .longBody(expected: 2, got: 3))
    #expect(HTTPMessage.parse("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n3\r\nabc\r\n").problem == .unfinishedChunks)
    #expect(HTTPMessage.parse("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\nzz\r\nabc\r\n0\r\n\r\n").problem == .badChunk)
}

@Test func responseToHeadEndsAtTheBlankLine() {
    let head = "HTTP/1.1 200 OK\r\nContent-Length: 231\r\n\r\n"
    #expect(HTTPMessage.parse(head).problem == .shortBody(expected: 231, got: 0))
    #expect(HTTPMessage.parse(head, answering: "HEAD").problem == nil)
    #expect(HTTPMessage.parse("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n", answering: "HEAD").problem == nil)
    #expect(HTTPMessage.parse(head + "abc", answering: "HEAD").problem == .bodyAfterHead(got: 3))
    #expect(HTTPMessage.parse(head, answering: "GET").problem == .shortBody(expected: 231, got: 0))
    #expect(HTTPMessage.parse("HEAD / HTTP/1.1\r\nHost: web\r\n\r\n").method == "HEAD")
    #expect(HTTPMessage.parse(head).method == nil)
}

@Test func messageParserJoinsChunks() throws {
    let message = HTTPMessage.parse("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nhello\r\n1\r\n!\r\n0\r\nX-Sum: 6\r\n\r\n")
    #expect(message.problem == nil)
    #expect(message.body == "hello!")
    #expect(try #require(message.chunks).map(\.data) == ["hello", "!"])
    #expect(message.trailers == [.init(name: "X-Sum", value: "6")])
}
