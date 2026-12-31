import Foundation
import LearnCore

/// An HTTP/1.1 message as the client side of the HTTP Client reads it: start line, fields and
/// body, with chunked bodies decoded. It reads what arrived and says what is missing instead of
/// throwing, because the screen has to show a broken response too.
///
/// Like everywhere in the app, each character of the raw string is one byte (0–255).
public struct HTTPMessage: Hashable, Sendable {
    public struct Field: Hashable, Sendable {
        public let name: String
        public let value: String
    }

    /// One chunk of a chunked body: the size line as sent, and its bytes.
    public struct Chunk: Hashable, Sendable {
        public let sizeLine: String
        public let data: String
    }

    /// "GET / HTTP/1.1" or "HTTP/1.1 200 OK".
    public let startLine: String
    public let fields: [Field]
    /// The body after removing the chunked framing.
    public let body: String
    /// Only for chunked bodies.
    public let chunks: [Chunk]?
    public let trailers: [Field]
    /// What did not add up: no blank line, a body shorter than its Content-Length, a chunk cut short.
    public let problem: Problem?

    public enum Problem: Hashable, Sendable {
        case empty
        case noEndOfHeaders
        case shortBody(expected: Int, got: Int)
        case longBody(expected: Int, got: Int)
        case badChunk
        case unfinishedChunks
        /// Bytes after the headers of a response to HEAD, which never has a body.
        case bodyAfterHead(got: Int)
    }

    /// The method of a request, if the start line is a request line.
    public var method: String? {
        guard let first = startLine.split(separator: " ").first, statusCode == nil else { return nil }
        return String(first)
    }

    /// The status code of a response, if the start line is a status line.
    public var statusCode: Int? {
        let parts = startLine.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count >= 2, parts[0].hasPrefix("HTTP/") else { return nil }
        return Int(parts[1])
    }

    public var reason: String {
        let parts = startLine.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: false)
        return parts.count == 3 ? String(parts[2]) : ""
    }

    public func field(_ name: String) -> String? {
        fields.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }?.value
    }

    public var isChunked: Bool {
        field("transfer-encoding")?.lowercased().contains("chunked") ?? false
    }

    /// The body as bytes, for images.
    public var bodyData: Data { Self.bytes(body) }

    /// The body as text: UTF-8 when it decodes as such, else one character per byte.
    public var bodyText: String {
        String(data: bodyData, encoding: .utf8) ?? body
    }

    /// What goes on the wire for a message typed on screen: every line break becomes CRLF, and the
    /// text its UTF-8, one character per byte. An "á" is two bytes, and counts as two in Content-Length.
    public static func wire(typed: String) -> String {
        let text = typed.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\n", with: "\r\n")
        return String(String.UnicodeScalarView(text.utf8.map { Unicode.Scalar($0) }))
    }

    /// What web is still waiting for when this request ends before it is complete; nil when the
    /// request is whole, or broken in a way that web answers.
    public func missingPart(language: AppLanguage) -> String? {
        switch problem {
        case .empty:
            language.t("the request is empty, so web is still waiting for the request line.",
                       "o pedido está vazio, e web ainda espera a linha de pedido.")
        case .noEndOfHeaders:
            language.t("the request has no blank line, so web is still waiting for the rest of the headers.",
                       "o pedido não tem a linha vazia, e web ainda espera o resto dos cabeçalhos.")
        case .shortBody(let expected, let got):
            language.t("the Content-Length says \(expected) and the body has \(got), so web is still waiting for \(Self.count(expected - got, language)).",
                       "o Content-Length diz \(expected) e o corpo tem \(got), e web ainda espera \(Self.count(expected - got, language)).")
        // web only reads a body with Content-Length: it does answer a chunked request.
        case .unfinishedChunks, .longBody, .badChunk, .bodyAfterHead, nil:
            nil
        }
    }

    /// How many lines web's `/stream/<n>` sends, however many are asked for: the same number as in `net.ts`.
    static let streamLimit = 50

    /// What the response alone doesn't explain: why web rejected this request, or sent less than it
    /// asked for.
    public func remark(on response: HTTPMessage, language: AppLanguage) -> String? {
        if case .longBody(let expected, let got) = problem, response.statusCode == 400 {
            return language.t("The request's Content-Length says \(expected) and its body has \(Self.count(got, language)), so web refused it.",
                              "O Content-Length do pedido diz \(expected) e o corpo tem \(Self.count(got, language)), então web o recusou.")
        }
        if let lines = startLine.firstMatch(of: #/^\S+ /stream/(\d+) /#), Int(lines.1).map({ $0 > Self.streamLimit }) ?? true, response.statusCode == 200 {
            return language.t("The application on web sends at most \(Self.streamLimit) lines at this address.",
                              "A aplicação de web manda no máximo \(Self.streamLimit) linhas neste endereço.")
        }
        return nil
    }

    private static func count(_ bytes: Int, _ language: AppLanguage) -> String {
        bytes == 1 ? "1 byte" : "\(bytes) bytes"
    }

    static func bytes(_ raw: String) -> Data {
        Data(raw.unicodeScalars.map { UInt8(truncatingIfNeeded: $0.value) })
    }

    /// Reads a request, or a response when `method` names the request it answers. A response to
    /// HEAD ends at the blank line: its Content-Length and Transfer-Encoding describe the body GET
    /// would get, not bytes that follow (RFC 9112, section 6.3).
    public static func parse(_ raw: String, answering method: String? = nil) -> HTTPMessage {
        guard !raw.isEmpty else {
            return HTTPMessage(startLine: "", fields: [], body: "", chunks: nil, trailers: [], problem: .empty)
        }
        let scalars = Array(raw.unicodeScalars)
        var cursor = 0

        /// The next line without its CRLF, or nil if there is no CRLF ahead.
        func line() -> String? {
            var i = cursor
            while i + 1 < scalars.count {
                if scalars[i] == "\r", scalars[i + 1] == "\n" {
                    let text = String(String.UnicodeScalarView(scalars[cursor..<i]))
                    cursor = i + 2
                    return text
                }
                i += 1
            }
            return nil
        }

        func rest() -> String { String(String.UnicodeScalarView(scalars[cursor...])) }

        /// Field lines up to the blank line; `complete` is false when the blank line never came.
        func fieldLines() -> (fields: [Field], complete: Bool) {
            var fields: [Field] = []
            while let text = line() {
                if text.isEmpty { return (fields, true) }
                guard let colon = text.firstIndex(of: ":") else { continue }
                fields.append(Field(
                    name: text[..<colon].trimmingCharacters(in: .whitespaces),
                    value: text[text.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                ))
            }
            return (fields, false)
        }

        guard let start = line() else {
            return HTTPMessage(startLine: raw, fields: [], body: "", chunks: nil, trailers: [], problem: .noEndOfHeaders)
        }
        let (fields, complete) = fieldLines()
        guard complete else {
            return HTTPMessage(startLine: start, fields: fields, body: "", chunks: nil, trailers: [], problem: .noEndOfHeaders)
        }
        let head = HTTPMessage(startLine: start, fields: fields, body: "", chunks: nil, trailers: [], problem: nil)

        if method == "HEAD" {
            let extra = rest()
            return extra.isEmpty ? head : head.with(body: extra, problem: .bodyAfterHead(got: extra.unicodeScalars.count))
        }

        if head.isChunked {
            var chunks: [Chunk] = []
            while true {
                guard let sizeLine = line() else {
                    return head.with(body: chunks.map(\.data).joined(), chunks: chunks, problem: .unfinishedChunks)
                }
                let hex = sizeLine.split(separator: ";").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
                guard let size = Int(hex, radix: 16) else {
                    return head.with(body: chunks.map(\.data).joined(), chunks: chunks, problem: .badChunk)
                }
                if size == 0 {
                    let (trailers, complete) = fieldLines()
                    return head.with(body: chunks.map(\.data).joined(), chunks: chunks, trailers: trailers,
                                     problem: complete ? nil : .unfinishedChunks)
                }
                guard cursor + size + 2 <= scalars.count,
                      scalars[cursor + size] == "\r", scalars[cursor + size + 1] == "\n" else {
                    return head.with(body: chunks.map(\.data).joined(), chunks: chunks, problem: .unfinishedChunks)
                }
                chunks.append(Chunk(sizeLine: sizeLine, data: String(String.UnicodeScalarView(scalars[cursor..<cursor + size]))))
                cursor += size + 2
            }
        }

        let body = rest()
        let length = body.unicodeScalars.count
        if let declared = head.field("content-length").flatMap(Int.init) {
            if length < declared { return head.with(body: body, problem: .shortBody(expected: declared, got: length)) }
            if length > declared { return head.with(body: body, problem: .longBody(expected: declared, got: length)) }
        }
        return head.with(body: body)
    }

    private func with(body: String, chunks: [Chunk]? = nil, trailers: [Field] = [], problem: Problem? = nil) -> HTTPMessage {
        HTTPMessage(startLine: startLine, fields: fields, body: body, chunks: chunks, trailers: trailers, problem: problem)
    }
}
