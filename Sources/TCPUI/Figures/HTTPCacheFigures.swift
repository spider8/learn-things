import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// The figures of "Caching and cookies".
enum HTTPCacheFigures: String, FigureGroup {
    case conditional = "conditional-get"

    var body: some View { ConditionalFigure() }
}

/// A copy that ages: the clock moves when the learner says so, and each request goes as far as it needs to.
private struct ConditionalFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var walk: CacheWalk = {
        var walk = CacheWalk()
        walk.ask()
        return walk
    }()
    /// The request's path: 0 idle, 1 has made the round.
    @State private var travelled: CGFloat = 1

    var body: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 8) {
                Button(lang.t("Ask for app.css", "Pedir app.css")) { ask() }.buttonStyle(.borderedProminent)
                Button(lang.t("+30 seconds", "+30 segundos")) { walk.wait(30) }
                Button(lang.t("Publish a new version", "Publicar versão nova")) { walk.publish() }
            }
            .figureControls()
            HStack(alignment: .top, spacing: 10) {
                cache
                server
            }
            journey
            FlowLayout(spacing: 6) {
                ValueChip(name: lang.t("clock", "relógio"), value: "\(walk.clock) s", tint: Theme.secondary)
                ValueChip(name: lang.t("last request", "último pedido"), value: "\(Numbers.integer(walk.received, language: lang)) bytes",
                          tint: walk.received == 0 ? Theme.pass : walk.received < 1000 ? HTTPInk.lineEnd : TokenPalette.identifier)
            }
            FigureNote(note(walk), reserving: notes, lines: .center)
                .frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.4), value: walk)
    }

    private func ask() {
        walk.ask()
        guard !still else { return }
        travelled = 0
        withAnimation(.easeInOut(duration: walk.last == .fresh ? 0.4 : 1.1)) { travelled = 1 }
    }

    // MARK: The two sides

    private var cache: some View {
        let age = walk.age ?? 0, fresh = walk.isFresh
        return FigureTile(tint: fresh ? Theme.pass : Theme.warn) {
            VStack(alignment: .leading, spacing: 7) {
                FigureNote(lang.t("the browser's copy", "a cópia do navegador"))
                FigureTitle("ETag: \"v\(walk.copy?.version ?? 0)\"", color: version(walk.copy?.version ?? 0), mono: true)
                // The bar is the lifetime: it fills with age, and full means expired.
                GeometryReader { box in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.track)
                        Capsule().fill(fresh ? Theme.pass : Theme.warn)
                            .frame(width: box.size.width * min(CGFloat(age) / CGFloat(CacheWalk.maxAge), 1))
                    }
                }
                .frame(height: 6)
                FigureNote(fresh ? lang.t("\(age) s of 60: **fresh**", "\(age) s de 60: **fresca**") : lang.t("\(age) s of 60: **stale**", "\(age) s de 60: **vencida**"), color: Theme.text)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var server: some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 7) {
                FigureNote(lang.t("what web has", "o que web tem"))
                FigureTitle("ETag: \"v\(walk.version)\"", color: version(walk.version), mono: true)
                Capsule().fill(.clear).frame(height: 6)
                FigureNote("max-age=60", color: Theme.text)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func version(_ number: Int) -> Color { number.isMultiple(of: 2) ? TokenPalette.keyword : TokenPalette.identifier }

    // MARK: The request and the response

    /// The last request's path: if fresh, it turns back at the door; otherwise, it goes to web.
    private var journey: some View {
        let outcome = walk.last ?? .fresh
        let ask = CacheWalk.request(known: walk.cited).split(separator: "\r\n").map(String.init)
        let answer = CacheWalk.response(outcome, version: walk.copy?.version ?? 1).split(separator: "\r\n").map(String.init)
        return VStack(spacing: 6) {
            if outcome == .fresh {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.uturn.backward.circle.fill").foregroundStyle(Theme.pass)
                    FigureTitle(lang.t("answered from the copy: nothing left the computer", "respondido pela cópia: nada saiu do computador"), color: Theme.pass)
                }
                .frame(maxWidth: .infinity)
                .opacity(travelled)
            } else {
                leg(ask, detail: nil, leftwards: false, tint: TokenPalette.identifier, progress: min(travelled * 2, 1))
                leg(answer, detail: outcome == .downloaded ? lang.t("+ a body of 48,000 bytes", "+ um corpo de 48.000 bytes") : lang.t("no body", "sem corpo"),
                    leftwards: true, tint: outcome == .downloaded ? TokenPalette.identifier : HTTPInk.lineEnd, progress: max(travelled * 2 - 1, 0))
            }
        }
        .frame(maxWidth: 520)
        .frame(minHeight: 176 * scale.figureScale)
        .accessibilityElement(children: .combine)
    }

    private func leg(_ lines: [String], detail: String?, leftwards: Bool, tint: Color, progress: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                Text(verbatim: line)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: i == 0 ? .semibold : .regular, design: .monospaced))
                    .foregroundStyle(i == 0 ? tint : line.hasPrefix("ETag") || line.hasPrefix("If-None") ? Theme.text : Theme.secondary)
            }
            if let detail { FigureNote(detail, color: tint) }
            LegArrow(leftwards: leftwards)
                .trim(from: 0, to: progress)
                .stroke(tint, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                .frame(height: 12)
        }
        .opacity(progress > 0 ? 1 : 0)
    }

    private func note(_ walk: CacheWalk) -> String {
        let outdated = walk.copy.map { $0.version != walk.version } ?? false
        if walk.isFresh, outdated {
            return lang.t("web has a new version, and nobody told the browser: for up to 60 s, the old copy is what it shows. That is the price of not asking.",
                          "web tem uma versão nova, e ninguém avisou o navegador: por até 60 s, ele mostra a cópia velha. É o preço de não perguntar.")
        }
        if !walk.isFresh {
            return lang.t("The copy is stale. It is not thrown away: the next request asks whether `ETag` is still the same.",
                          "A cópia venceu. Ela não é jogada fora: o próximo pedido pergunta se a `ETag` ainda é a mesma.")
        }
        switch walk.last {
        case .notModified: return lang.t("web compared the tags and sent only headers. The copy is worth another 60 s.",
                                         "web comparou as etiquetas e mandou só cabeçalhos. A cópia vale por mais 60 s.")
        case .downloaded: return lang.t("The whole file came, with its `ETag` and its deadline. Now ask again, before and after 60 s.",
                                        "Veio o arquivo inteiro, com a `ETag` e o prazo dele. Agora peça de novo, antes e depois dos 60 s.")
        default: return lang.t("While the copy is fresh, asking costs nothing: no request, no waiting.",
                               "Enquanto a cópia está fresca, pedir não custa nada: não há pedido nem espera.")
        }
    }

    /// One note for each possible state, to reserve the height of the tallest.
    private var notes: [String] {
        var first = CacheWalk(); first.ask()
        var again = first; again.ask()
        var stale = first; stale.wait(60)
        var checked = stale; checked.ask()
        var outdated = first; outdated.publish()
        return [first, again, stale, checked, outdated].map(note)
    }
}

private struct LegArrow: Shape {
    let leftwards: Bool

    func path(in rect: CGRect) -> Path {
        let start = leftwards ? rect.maxX : rect.minX, end = leftwards ? rect.minX : rect.maxX
        let back: CGFloat = leftwards ? 7 : -7
        return Path { path in
            path.move(to: CGPoint(x: start, y: rect.midY))
            path.addLine(to: CGPoint(x: end, y: rect.midY))
            path.move(to: CGPoint(x: end + back, y: rect.midY - 4))
            path.addLine(to: CGPoint(x: end, y: rect.midY))
            path.addLine(to: CGPoint(x: end + back, y: rect.midY + 4))
        }
    }
}
