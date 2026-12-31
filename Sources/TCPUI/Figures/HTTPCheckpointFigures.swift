import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// The panel figure of the `persistent` checkpoint. The one for `chunked` is the reading's, smaller.
enum HTTPCheckpointFigures: String, FigureGroup {
    case persistent = "persistent-buffer"

    var body: some View { PersistentFigure() }
}

/// Two requests on a stream cut at one point: the buffer, what has left it and the responses.
private struct PersistentFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var cut = 41

    var body: some View {
        let steps = PersistentFeed.steps(cut: cut)
        VStack(spacing: 12) {
            HTTPSlider(label: lang.t("cut at", "corte em"), value: $cut, range: 1...60, text: cut == 60 ? lang.t("no cut", "sem corte") : "\(cut)", widest: lang.t("no cut", "sem corte"))
            FigureSteps(notes: steps.indices.map { note(steps, $0) }) { index in
                VStack(spacing: 12) {
                    tape(steps[index])
                    FlowLayout(spacing: 6) {
                        ForEach(0..<2, id: \.self) { i in
                            ValueChip(name: "GET \(i == 0 ? "/a" : "/b")", value: steps[index].answered > i ? "200" : "…", tint: steps[index].answered > i ? tint(i) : Theme.secondary)
                        }
                    }
                }
            }
            // In the panel, the button label doesn't fit beside the slider.
            .labelStyle(.iconOnly)
            .id(cut)
        }
    }

    private func tint(_ request: Int) -> Color { request == 0 ? TokenPalette.identifier : TokenPalette.keyword }

    private func tape(_ step: PersistentFeed.Step) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                WireLine(bytes: line.text, start: line.start, cuts: cut < 60 ? [cut] : []) { position in
                    if position >= step.arrived { return WireInk(faint: true) }
                    return position < step.consumed ? WireInk(tint: tint(i / 3), strong: true) : WireInk(tint: HTTPInk.waiting)
                }
                .padding(.top, i == 3 ? 6 : 0)
            }
            FlowLayout(spacing: 10) {
                InkKey(name: lang.t("in the buffer", "no buffer"), tint: HTTPInk.waiting)
                InkKey(name: lang.t("answered", "respondido"), tint: tint(0))
            }
            .padding(.top, 4)
        }
    }

    private var lines: [(start: Int, text: String)] {
        var start = 0
        return PersistentFeed.requests.flatMap { request -> [String] in
            request.split(separator: "\r\n", omittingEmptySubsequences: false).dropLast().map { $0 + "\r\n" }
        }.map { line in
            defer { start += line.utf8.count }
            return (start, line)
        }
    }

    private func note(_ steps: [PersistentFeed.Step], _ index: Int) -> String {
        let step = steps[index], left = step.arrived - step.consumed
        if step.isArrival {
            let brought = step.arrived - (index == 0 ? 0 : steps[index - 1].arrived)
            return brought == left
                ? lang.t("`receive` with \(lang.many(brought, "byte", "bytes", "byte", "bytes")).", "`receive` com \(lang.many(brought, "byte", "bytes", "byte", "bytes")).")
                : lang.t("`receive` with \(lang.many(brought, "byte", "bytes", "byte", "bytes")), added to what was left: \(left).", "`receive` com \(lang.many(brought, "byte", "bytes", "byte", "bytes")), \(brought == 1 ? "somado" : "somados") ao que sobrou: \(left).")
        }
        let next = index + 1 < steps.count && !steps[index + 1].isArrival
        if left == 0 { return lang.t("The request is whole: answer it. The buffer is empty, and the connection goes on.", "O pedido está inteiro: responda. O buffer ficou vazio, e a conexão continua.") }
        return next
            ? lang.t("The first is whole: answer it. The \(left == 1 ? "byte left is" : "\(left) bytes left are") another request: go around again.", "O primeiro está inteiro: responda. \(left == 1 ? "O byte que sobra é" : "Os \(left) bytes que sobram são") outro pedido: mais uma volta.")
            : lang.t("The first is whole: answer it. The \(left) left over start the next one: keep them.", "O primeiro está inteiro: responda. Os \(left) que sobram são o começo do próximo: guarde.")
    }
}
