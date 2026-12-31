import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// The connection state machine, with one token for each end.
enum StateFigures: String, FigureGroup {
    case machine = "tcp-state-machine"

    var body: some View {
        switch self {
        case .machine: StateMachineFigure()
        }
    }
}

private struct StateMachineFigure: View {
    private enum Choice: Hashable {
        case route(ConnectionStates.Route), free
    }

    @Environment(\.appLanguage) private var lang
    @State private var choice = Choice.route(.normal)
    @State private var history = [ConnectionStates()]
    @State private var last: String?

    var body: some View {
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Path", "Percurso"), selection: $choice, options: [
                (.route(.normal), lang.t("ana closes first", "ana fecha antes")),
                (.route(.together), lang.t("FIN with ack", "FIN com ack")),
                (.route(.simultaneous), lang.t("both at once", "os dois juntos")),
                (.route(.half), lang.t("half closed", "meio fechada")),
                (.route(.reset), "RST"),
                (.free, lang.t("you decide", "você decide")),
            ])
            switch choice {
            case .route(let route): ready(route).id(route)
            case .free: free
            }
        }
    }

    private func ready(_ route: ConnectionStates.Route) -> some View {
        let actions = ConnectionStates.actions(route)
        let machines = actions.reduce(into: [ConnectionStates()]) { list, action in
            var next = list[list.count - 1]
            next.perform(action)
            list.append(next)
        }
        var notes = [StateStory.start(lang)] + actions.indices.map { StateStory.tell(actions[$0], from: machines[$0], to: machines[$0 + 1], lang) }
        if let ending = StateStory.ending(route, lang) { notes[notes.count - 1] += " " + ending }
        return FigureSteps(notes: notes, pace: .milliseconds(2200)) { step in StateBoard(machine: machines[step]) }
    }

    private var free: some View {
        let machine = history[history.count - 1]
        return VStack(spacing: 14) {
            StateBoard(machine: machine)
                .animation(.smooth(duration: 0.45), value: machine)
            FigureNote(last ?? StateStory.start(lang), reserving: [StateStory.longest(lang)], lines: .center).frame(maxWidth: 560)
            FlowLayout(spacing: 6) {
                ForEach(StateStory.allActions, id: \.self) { action in
                    Button(StateStory.button(action, machine, lang)) { perform(action) }
                        .disabled(!machine.possible.contains(action))
                }
                Button(lang.t("Undo", "Desfazer")) {
                    history.removeLast()
                    last = nil
                }
                .disabled(history.count == 1)
                Button(lang.t("Start over", "Recomeçar")) {
                    history = [ConnectionStates()]
                    last = nil
                }
                .disabled(history.count == 1)
            }
            .figureControls()
        }
    }

    private func perform(_ action: ConnectionStates.Action) {
        let before = history[history.count - 1]
        var next = before
        next.perform(action)
        history.append(next)
        last = StateStory.tell(action, from: before, to: next, lang)
    }
}

/// What each action does, in words.
@MainActor private enum StateStory {
    typealias Machine = ConnectionStates

    static let allActions: [Machine.Action] = [
        .connect, .deliver(from: .ana), .deliver(from: .web), .close(.ana), .close(.web), .abort(.ana), .abort(.web), .expire(.ana), .expire(.web),
    ]

    static func name(_ side: Machine.Side) -> String { side == .ana ? "ana" : "web" }

    static func start(_ lang: AppLanguage) -> String {
        lang.t("web listens on its port. ana has no connection yet.", "web escuta na porta dela. ana ainda não tem conexão.")
    }

    static func longest(_ lang: AppLanguage) -> String {
        lang.t("web's program closes: it sends FIN+ACK, with the ack it owed, and goes from CLOSE_WAIT to LAST_ACK. It stays there until its program closes.",
               "O programa de web fecha: ela manda FIN+ACK, com o ack que devia, e vai de CLOSE_WAIT a LAST_ACK. Ela fica ali até o programa dela fechar.")
    }

    static func button(_ action: Machine.Action, _ machine: Machine, _ lang: AppLanguage) -> String {
        switch action {
        case .connect: return lang.t("ana connects", "ana conecta")
        case .close(let side): return lang.t("\(name(side)) closes", "\(name(side)) fecha")
        case .abort(let side): return lang.t("\(name(side)) aborts", "\(name(side)) aborta")
        case .expire(let side): return lang.t("2 MSL pass for \(name(side))", "passam 2 MSL de \(name(side))")
        case .deliver(let side):
            let kind = machine.wire.first { $0.from == side }?.kind.rawValue ?? lang.t("segment", "segmento")
            return lang.t("deliver \(name(side))'s \(kind)", "entregar o \(kind) de \(name(side))")
        }
    }

    static func tell(_ action: Machine.Action, from before: Machine, to after: Machine, _ lang: AppLanguage) -> String {
        switch action {
        case .connect:
            return lang.t("ana's program connects: ana sends **SYN** and waits in SYN_SENT.", "O programa de ana conecta: ana manda **SYN** e espera em SYN_SENT.")
        case .close(let side):
            let kind = after.wire.last { $0.from == side }?.kind.rawValue ?? "FIN", owed = before.wire.contains { $0.from == side && $0.held }
            return lang.t("\(name(side))'s program closes: it sends **\(kind)**\(owed ? ", with the ack it owed," : "") and goes from \(before.state(side).rawValue) to \(after.state(side).rawValue).",
                          "O programa de \(name(side)) fecha: ela manda **\(kind)**\(owed ? ", com o ack que devia," : "") e vai de \(before.state(side).rawValue) a \(after.state(side).rawValue).")
        case .abort(let side) where before.state(side) == .synSent:
            return lang.t("\(name(side)) gives up and forgets everything right away. No **RST** leaves: \(name(side.other)) has not answered yet.",
                          "\(name(side)) desiste e esquece tudo na hora. Nenhum **RST** sai: \(name(side.other)) ainda não respondeu.")
        case .abort(let side):
            return lang.t("\(name(side)) gives up: it sends **RST** and forgets everything right away.", "\(name(side)) desiste: manda **RST** e esquece tudo na hora.")
        case .expire(let side):
            return lang.t("Two maximum segment lifetimes have passed. No segment of this connection can still be on the way, and \(name(side)) forgets it.",
                          "Passaram duas vidas máximas de um segmento. Nada desta conexão ainda pode estar no caminho, e \(name(side)) a esquece.")
        case .deliver(let from):
            let to = from.other, kind = before.wire.first { $0.from == from }?.kind.rawValue ?? "", answer = after.wire.last { $0.from == to && $0.id > (before.wire.map(\.id).max() ?? 0) }
            var text = lang.t("\(name(from))'s **\(kind)** reaches \(name(to))", "O **\(kind)** de \(name(from)) chega a \(name(to))")
            let old = before.state(to), new = after.state(to)
            if old != new {
                text += lang.t(", which goes from \(old.rawValue) to \(new.rawValue)", ", que vai de \(old.rawValue) a \(new.rawValue)")
            } else {
                text += lang.t(", which stays in \(new.rawValue)", ", que continua em \(new.rawValue)")
            }
            if let answer, answer.held {
                text += lang.t(" and owes an **\(answer.kind.rawValue)**", " e deve um **\(answer.kind.rawValue)**")
            } else if let answer { text += lang.t(" and answers with **\(answer.kind.rawValue)**", " e responde com **\(answer.kind.rawValue)**") }
            text += "."
            if new == .closeWait, old != new { text += lang.t(" It stays there until its program closes.", " Ela fica ali até o programa dela fechar.") }
            return text
        }
    }

    static func ending(_ route: Machine.Route, _ lang: AppLanguage) -> String? {
        switch route {
        case .half: lang.t("ana can still receive, and web can still send, for as long as web likes.", "ana ainda pode receber, e web ainda pode mandar, por quanto tempo quiser.")
        case .reset: lang.t("There is no farewell and no TIME_WAIT.", "Não há despedida nem TIME_WAIT.")
        case .simultaneous: lang.t("Here both ends went through TIME_WAIT.", "Aqui as duas pontas passaram por TIME_WAIT.")
        case .normal: lang.t("web, which closed second, never went through TIME_WAIT.", "web, que fechou depois, nunca passou por TIME_WAIT.")
        case .together: nil
        }
    }
}

/// The board: the states in their places, the transitions between them and the two tokens.
private struct StateBoard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let machine: ConnectionStates

    private static let natural = CGSize(width: 352, height: 384)
    private static let box = CGSize(width: 94, height: 27)

    private struct Edge {
        let from: TCPState
        let to: TCPState
        /// What makes it move from one to the other.
        let label: String
        let at: CGPoint
        var trailing = false
    }

    var body: some View {
        VStack(spacing: 12) {
            FitDiagram(natural: Self.natural, upTo: 1.3 * scale.figureScale) { zoom in
                ZStack {
                    ForEach(edges(lang).indices, id: \.self) { i in edge(edges(lang)[i], zoom) }
                    ForEach(places, id: \.index) { place in state(place.state, place.point, zoom) }
                    token(.ana, zoom)
                    token(.web, zoom)
                }
            }
            wire
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    // MARK: Places

    /// CLOSED appears twice, at the start and at the end: the token doesn't need to cross the
    /// drawing to finish.
    private var places: [(index: Int, state: TCPState, point: CGPoint)] {
        TCPState.allCases.enumerated().map { ($0, $1, Self.point($1)) } + [(TCPState.allCases.count, .closed, Self.end)]
    }

    private static let end = CGPoint(x: 301, y: 366)

    private static func point(_ state: TCPState) -> CGPoint {
        switch state {
        case .closed: CGPoint(x: 51, y: 18)
        case .listen: CGPoint(x: 301, y: 18)
        case .synSent: CGPoint(x: 51, y: 84)
        case .synReceived: CGPoint(x: 301, y: 84)
        case .established: CGPoint(x: 176, y: 146)
        case .finWait1: CGPoint(x: 51, y: 212)
        case .closeWait: CGPoint(x: 301, y: 212)
        case .finWait2: CGPoint(x: 51, y: 289)
        case .closing: CGPoint(x: 201, y: 289)
        case .lastAck: CGPoint(x: 301, y: 289)
        case .timeWait: CGPoint(x: 176, y: 366)
        }
    }

    private func edges(_ lang: AppLanguage) -> [Edge] {
        let closes = lang.t("closes", "fecha")
        return [
            Edge(from: .closed, to: .synSent, label: lang.t("connects", "conecta"), at: CGPoint(x: 58, y: 51)),
            Edge(from: .listen, to: .synReceived, label: "SYN", at: CGPoint(x: 294, y: 51), trailing: true),
            Edge(from: .synSent, to: .established, label: "SYN+ACK", at: CGPoint(x: 98, y: 125), trailing: true),
            Edge(from: .synReceived, to: .established, label: "ACK", at: CGPoint(x: 254, y: 125)),
            Edge(from: .established, to: .finWait1, label: closes, at: CGPoint(x: 98, y: 172), trailing: true),
            Edge(from: .established, to: .closeWait, label: "FIN", at: CGPoint(x: 254, y: 172)),
            Edge(from: .finWait1, to: .finWait2, label: "ACK", at: CGPoint(x: 44, y: 250), trailing: true),
            Edge(from: .finWait1, to: .closing, label: "FIN", at: CGPoint(x: 146, y: 245)),
            Edge(from: .finWait1, to: .timeWait, label: "FIN+ACK", at: CGPoint(x: 145, y: 316)),
            Edge(from: .finWait2, to: .timeWait, label: "FIN", at: CGPoint(x: 92, y: 334), trailing: true),
            Edge(from: .closing, to: .timeWait, label: "ACK", at: CGPoint(x: 203, y: 328)),
            Edge(from: .closeWait, to: .lastAck, label: closes, at: CGPoint(x: 294, y: 250), trailing: true),
            Edge(from: .lastAck, to: .closed, label: "ACK", at: CGPoint(x: 308, y: 328)),
            Edge(from: .timeWait, to: .closed, label: "2 MSL", at: CGPoint(x: 222, y: 349)),
        ]
    }

    // MARK: Drawing

    private func state(_ state: TCPState, _ point: CGPoint, _ zoom: CGFloat) -> some View {
        let here = ConnectionStates.Side.allCases.contains { machine.state($0) == state && place($0) == point }
        let kept = state.pocketName == state.rawValue, shape = RoundedRectangle(cornerRadius: 7 * zoom, style: .continuous)
        return Text(verbatim: state.rawValue)
            .font(.system(size: 11 * zoom, weight: .semibold, design: .monospaced))
            .foregroundStyle(here ? Theme.text : Theme.secondary)
            .frame(width: Self.box.width * zoom, height: Self.box.height * zoom)
            .background(TokenPalette.type.opacity(here ? 0.22 : 0), in: shape)
            .background(Theme.fill, in: shape)
            .overlay(shape.strokeBorder(here ? TokenPalette.type : Theme.tertiary.opacity(0.75), style: StrokeStyle(lineWidth: here ? 1.6 : 1, dash: kept ? [] : [4, 3])))
            .position(x: point.x * zoom, y: point.y * zoom)
    }

    private func edge(_ edge: Edge, _ zoom: CGFloat) -> some View {
        let a = Self.point(edge.from), b = edge.to == .closed ? Self.end : Self.point(edge.to)
        let start = border(a, toward: b), tip = border(b, toward: a), angle = atan2(tip.y - start.y, tip.x - start.x)
        return ZStack {
            Path { path in
                path.move(to: CGPoint(x: start.x * zoom, y: start.y * zoom))
                path.addLine(to: CGPoint(x: tip.x * zoom, y: tip.y * zoom))
                for turn in [CGFloat.pi * 0.83, -CGFloat.pi * 0.83] {
                    path.move(to: CGPoint(x: tip.x * zoom, y: tip.y * zoom))
                    path.addLine(to: CGPoint(x: (tip.x + 6 * cos(angle + turn)) * zoom, y: (tip.y + 6 * sin(angle + turn)) * zoom))
                }
            }
            .stroke(Theme.tertiary, style: StrokeStyle(lineWidth: 1.3 * zoom, lineCap: .round))
            Text(edge.label)
                .font(.system(size: 11 * zoom))
                .foregroundStyle(Theme.secondary)
                .fixedSize()
                .frame(width: 0, alignment: edge.trailing ? .trailing : .leading)
                .position(x: edge.at.x * zoom, y: edge.at.y * zoom)
        }
    }

    /// Where the line between two centers crosses the box edge, with some slack.
    private func border(_ center: CGPoint, toward other: CGPoint) -> CGPoint {
        let dx = other.x - center.x, dy = other.y - center.y
        let t = min(dx == 0 ? .infinity : (Self.box.width / 2 + 3) / abs(dx), dy == 0 ? .infinity : (Self.box.height / 2 + 3) / abs(dy))
        return CGPoint(x: center.x + dx * t, y: center.y + dy * t)
    }

    private func place(_ side: ConnectionStates.Side) -> CGPoint {
        let state = machine.state(side), started = machine != ConnectionStates()
        return state == .closed && started ? Self.end : Self.point(state)
    }

    private func token(_ side: ConnectionStates.Side, _ zoom: CGFloat) -> some View {
        let at = place(side)
        return Text(verbatim: side == .ana ? "ana" : "web")
            .font(.system(size: 11 * zoom, weight: .bold, design: .monospaced))
            .foregroundStyle(Theme.panel)
            .frame(width: 32 * zoom, height: 16 * zoom)
            .background(Self.tint(side), in: .capsule)
            .position(x: (at.x + (side == .ana ? -30 : 30)) * zoom, y: (at.y - Self.box.height / 2 - 2) * zoom)
    }

    static func tint(_ side: ConnectionStates.Side) -> Color { side == .ana ? TokenPalette.identifier : TokenPalette.op }

    private var wire: some View {
        VStack(spacing: 6) {
            FigureNote(lang.t("on the wire", "no fio"))
            HStack(alignment: .top, spacing: 14) {
                lane(.ana)
                lane(.web)
            }
        }
    }

    private func lane(_ side: ConnectionStates.Side) -> some View {
        let segments = machine.wire.filter { $0.from == side }, s = scale.figureScale
        return HStack(spacing: 5) {
            if side == .ana { ForEach(segments.reversed()) { chip($0) } }
            FigureArrow(symbol: side == .ana ? "arrow.right" : "arrow.left")
            if side == .web { ForEach(segments) { chip($0) } }
        }
        .frame(maxWidth: 170 * s, minHeight: 24 * s, alignment: side == .ana ? .trailing : .leading)
    }

    private func chip(_ segment: ConnectionStates.Segment) -> some View {
        let color = switch segment.kind {
        case .syn, .synAck: SegmentPalette.color(.syn)
        case .ack: SegmentPalette.color(.ack)
        case .fin, .finAck: SegmentPalette.color(.fin)
        case .rst: SegmentPalette.color(.rst)
        }
        return Text(verbatim: segment.kind.rawValue)
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(color)
            .fixedSize()
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(segment.held ? 0 : 0.15), in: .rect(cornerRadius: Theme.chipRadius))
            .overlay { if segment.held { RoundedRectangle(cornerRadius: Theme.chipRadius).strokeBorder(color, style: StrokeStyle(lineWidth: 1, dash: [3, 2])) } }
            .transition(.opacity.combined(with: .offset(x: segment.from == .ana ? -18 : 18)))
    }

    private var spoken: String {
        let wire = machine.wire.map { "\($0.kind.rawValue) \(lang.t("from", "de")) \($0.from == .ana ? "ana" : "web")\($0.held ? lang.t(", not sent yet", ", que ainda não saiu") : "")" }.joined(separator: ", ")
        return "ana: \(machine.ana.rawValue); web: \(machine.web.rawValue); " + lang.t("on the wire: ", "no fio: ") + (wire.isEmpty ? lang.t("nothing", "nada") : wire)
    }
}
