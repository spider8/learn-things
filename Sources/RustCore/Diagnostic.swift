import Foundation
import LearnCore

/// Uma mensagem do compilador, lida do `--error-format=json` do rustc.
public struct Diagnostic: Sendable, Hashable, Identifiable {
    public enum Level: String, Sendable, Hashable {
        case error, warning, note, help
        case failureNote = "failure-note"
        case other

        init(raw: String) {
            if raw.hasPrefix("error") { self = .error } else { self = Level(rawValue: raw) ?? .other }
        }
    }

    public struct Span: Sendable, Hashable {
        public let file: String
        public let line: Int
        public let column: Int
        public let endLine: Int
        public let endColumn: Int
        public let label: String?
        public let isPrimary: Bool
    }

    public let id: Int
    public let level: Level
    public let message: String
    /// "E0382"; lints como `unused_variables` ficam em `lint`.
    public let code: String?
    public let lint: String?
    /// A explicação longa do `rustc --explain`, em inglês.
    public let explanation: String?
    public let spans: [Span]
    /// As notas e ajudas ("help: consider cloning the value…").
    public let children: [Child]
    /// O texto como o terminal mostraria, com o trecho de código e as setas.
    public let rendered: String

    public struct Child: Sendable, Hashable {
        public let level: Level
        public let message: String
    }

    public var primarySpan: Span? { spans.first(where: \.isPrimary) ?? spans.first }

    /// A linha principal, se ela cai no arquivo indicado (aceita tanto `main.rs` quanto `src/main.rs`).
    public func line(in file: String) -> Int? {
        guard let span = primarySpan, Self.matches(span.file, file: file) else { return nil }
        return span.line
    }

    /// O nome do arquivo principal sem o prefixo `src/` que o Cargo acrescenta.
    public var normalizedFile: String? {
        guard let file = primarySpan?.file else { return nil }
        return file.hasPrefix("src/") ? String(file.dropFirst(4)) : file
    }

    public static func matches(_ spanFile: String, file: String) -> Bool {
        spanFile == file || spanFile == "src/\(file)" || (file.hasPrefix("src/") && spanFile == String(file.dropFirst(4)))
    }

    /// Lê a saída de erro do rustc: um objeto JSON por linha. Linhas que não são JSON (o rustc
    /// morrendo, o linker reclamando) viram um erro com o texto cru.
    public static func parse(_ stderr: String) -> [Diagnostic] {
        var out: [Diagnostic] = []
        var loose: [String] = []
        for line in stderr.split(separator: "\n", omittingEmptySubsequences: true) {
            guard line.first == "{", let data = line.data(using: .utf8),
                  let raw = try? JSONDecoder().decode(Raw.self, from: data) else {
                loose.append(String(line))
                continue
            }
            if raw.messageType != nil, raw.messageType != "diagnostic" { continue }
            let level = Level(raw: raw.level)
            // "aborting due to 1 previous error" e "For more information…" repetem o que já está
            // nas mensagens de verdade.
            if level == .failureNote { continue }
            if level == .error, raw.spans.isEmpty, raw.message.hasPrefix("aborting due to") { continue }
            if level == .warning, raw.spans.isEmpty, raw.message.hasSuffix("emitted") { continue }
            let isLint = raw.code.map { !$0.code.hasPrefix("E") } ?? false
            out.append(Diagnostic(
                id: out.count,
                level: level,
                message: raw.message,
                code: isLint ? nil : raw.code?.code,
                lint: isLint ? raw.code?.code : nil,
                explanation: raw.code?.explanation,
                spans: raw.spans.map {
                    Span(file: $0.fileName, line: $0.lineStart, column: $0.columnStart, endLine: $0.lineEnd,
                         endColumn: $0.columnEnd, label: $0.label, isPrimary: $0.isPrimary)
                },
                children: raw.children.filter { !$0.message.isEmpty }.map { Child(level: Level(raw: $0.level), message: $0.message) },
                rendered: (raw.rendered ?? raw.message)
                    // As notas que apontam para a biblioteca padrão trazem o caminho da build do
                    // rustc, com o hash do commit; sem ele sobra library/alloc/src/macros.rs.
                    .replacing(#/\/rustc\/[0-9a-f]{7,}\//#, with: "")
                    .trimmingCharacters(in: .newlines)
            ))
        }
        let text = loose.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
            out.append(Diagnostic(id: out.count, level: .error, message: text.split(separator: "\n").first.map(String.init) ?? text,
                                  code: nil, lint: nil, explanation: nil, spans: [], children: [], rendered: text))
        }
        return out
    }

    /// Lê a saída JSON do `cargo build --message-format=json` ou `cargo test --no-run --message-format=json`.
    /// Devolve os diagnósticos do compilador e os executáveis produzidos.
    public static func parseCargo(stdout: String, stderr: String = "") -> (diagnostics: [Diagnostic], executables: [URL]) {
        var messageLines: [String] = []
        var executables: [URL] = []
        for line in stdout.split(separator: "\n", omittingEmptySubsequences: true) {
            guard line.first == "{", let data = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let reason = obj["reason"] as? String else { continue }
            if reason == "compiler-message", let message = obj["message"],
               let msgData = try? JSONSerialization.data(withJSONObject: message),
               let msgLine = String(data: msgData, encoding: .utf8) {
                messageLines.append(msgLine)
            } else if reason == "compiler-artifact", let exe = obj["executable"] as? String, !exe.isEmpty {
                let url = URL(fileURLWithPath: exe)
                if !executables.contains(url) { executables.append(url) }
            }
        }
        var diagnostics = parse(messageLines.joined(separator: "\n"))
        if diagnostics.filter({ $0.level == .error }).isEmpty {
            let trimmed = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.contains("error:") {
                let lines = trimmed.split(separator: "\n").map(String.init)
                let firstError = lines.first { $0.trimmingCharacters(in: .whitespaces).hasPrefix("error") } ?? lines.first ?? trimmed
                diagnostics.append(Diagnostic(id: diagnostics.count, level: .error, message: firstError,
                                              code: nil, lint: nil, explanation: nil, spans: [], children: [], rendered: trimmed))
            }
        }
        return (diagnostics, executables)
    }

    private struct Raw: Decodable {
        let messageType: String?
        let message: String
        let level: String
        let code: Code?
        let spans: [RawSpan]
        let children: [RawChild]
        let rendered: String?

        enum CodingKeys: String, CodingKey {
            case messageType = "$message_type"
            case message, level, code, spans, children, rendered
        }
    }

    private struct Code: Decodable {
        let code: String
        let explanation: String?
    }

    private struct RawSpan: Decodable {
        let fileName: String
        let lineStart: Int
        let lineEnd: Int
        let columnStart: Int
        let columnEnd: Int
        let isPrimary: Bool
        let label: String?

        enum CodingKeys: String, CodingKey {
            case fileName = "file_name", lineStart = "line_start", lineEnd = "line_end"
            case columnStart = "column_start", columnEnd = "column_end", isPrimary = "is_primary", label
        }
    }

    private struct RawChild: Decodable {
        let message: String
        let level: String
    }
}
