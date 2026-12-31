import CodeCore
import Foundation
import LearnCore

/// The rustc and Cargo messages in JSON format (`--error-format=json`, `--message-format=json`).
public extension Diagnostic {
    static func parseRustc(_ stderr: String) -> [Diagnostic] {
        var out: [Diagnostic] = []
        var loose: [String] = []
        for line in stderr.split(separator: "\n", omittingEmptySubsequences: true) {
            guard line.first == "{", let data = line.data(using: .utf8),
                  let raw = try? JSONDecoder().decode(Raw.self, from: data) else {
                loose.append(String(line))
                continue
            }
            if raw.messageType != nil, raw.messageType != "diagnostic" { continue }
            // "aborting due to 1 previous error" and "For more information…" repeat what's already
            // in the real messages.
            if raw.level == "failure-note" { continue }
            let level = Self.level(raw.level)
            if level == .error, raw.spans.isEmpty, raw.message.hasPrefix("aborting due to") { continue }
            if level == .warning, raw.spans.isEmpty, raw.message.hasSuffix("emitted") { continue }
            let isLint = raw.code.map { !$0.code.hasPrefix("E") } ?? false
            let span = raw.spans.first(where: \.isPrimary) ?? raw.spans.first
            out.append(Diagnostic(
                id: out.count,
                level: level,
                message: raw.message,
                file: span?.fileName,
                line: span?.lineStart,
                column: span?.columnStart,
                code: isLint ? nil : raw.code?.code,
                lint: isLint ? raw.code?.code : nil,
                explanation: raw.code?.explanation.map(resolvingLinks),
                rendered: withoutBuildPath(raw.rendered ?? raw.message).trimmingCharacters(in: .newlines)
            ))
        }
        let text = loose.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
            out.append(Diagnostic(id: out.count, level: .error, message: text.split(separator: "\n").first.map(String.init) ?? text,
                                  rendered: text))
        }
        return out
    }

    /// What points to the standard library carries the rustc build path, with the commit hash;
    /// without it what's left is library/alloc/src/macros.rs.
    internal static func withoutBuildPath(_ text: String) -> String {
        text.replacing(#/\/rustc\/[0-9a-f]{7,}\//#, with: "")
    }

    /// Reads the JSON output of `cargo build --message-format=json` or `cargo test --no-run
    /// --message-format=json`. Returns the compiler diagnostics and the executables produced.
    static func parseCargo(stdout: String, stderr: String = "") -> (diagnostics: [Diagnostic], executables: [URL]) {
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
        // With the tests included, the same file is compiled twice and each warning comes repeated.
        var seen: Set<String> = []
        var diagnostics = parseRustc(messageLines.joined(separator: "\n")).filter { seen.insert($0.rendered).inserted }
        if diagnostics.filter({ $0.level == .error }).isEmpty {
            let trimmed = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.contains("error:") {
                let lines = trimmed.split(separator: "\n").map(String.init)
                let firstError = lines.first { $0.trimmingCharacters(in: .whitespaces).hasPrefix("error") } ?? lines.first ?? trimmed
                diagnostics.append(Diagnostic(id: diagnostics.count, level: .error, message: firstError, rendered: trimmed))
            }
        }
        return (diagnostics, executables)
    }

    /// The `rustc --explain` explanation uses reference links (`[shadowing]`, with the address at
    /// the end of the text), which the app's Markdown reader would show with the brackets. Here
    /// they become `[shadowing](https://…)`, except in code blocks.
    internal static func resolvingLinks(_ text: String) -> String {
        var addresses: [String: String] = [:]
        var lines = text.components(separatedBy: "\n")
        lines.removeAll { line in
            guard let match = line.wholeMatch(of: /\[([^\]]+)\]:\s*(\S+)\s*/) else { return false }
            addresses[match.output.1.lowercased()] = String(match.output.2)
            return true
        }
        guard !addresses.isEmpty else { return text }
        var inCode = false
        return lines.map { line in
            if line.hasPrefix("```") { inCode.toggle() }
            guard !inCode else { return line }
            return line.replacing(/\[([^\]]+)\](?:\[([^\]]*)\])?(?!\()/) { match in
                let label = match.output.2.flatMap { $0.isEmpty ? nil : $0 } ?? match.output.1
                return addresses[label.lowercased()].map { "[\(match.output.1)](\($0))" } ?? String(match.output.0)
            }
        }.joined(separator: "\n")
    }

    private static func level(_ raw: String) -> Level {
        raw.hasPrefix("error") ? .error : Level(rawValue: raw) ?? .other
    }

    private struct Raw: Decodable {
        let messageType: String?
        let message: String
        let level: String
        let code: Code?
        let spans: [RawSpan]
        let rendered: String?

        enum CodingKeys: String, CodingKey {
            case messageType = "$message_type"
            case message, level, code, spans, rendered
        }
    }

    private struct Code: Decodable {
        let code: String
        let explanation: String?
    }

    private struct RawSpan: Decodable {
        let fileName: String
        let lineStart: Int
        let columnStart: Int
        let isPrimary: Bool

        enum CodingKeys: String, CodingKey {
            case fileName = "file_name", lineStart = "line_start", columnStart = "column_start", isPrimary = "is_primary"
        }
    }
}
