import LearnCore
import LearnUI
import SwiftUI

/// Uma chamada em andamento.
package struct CallFrame: Identifiable {
    package enum State: Equatable {
        case running
        /// O que ela espera: `fatorial(2)`.
        case waiting(String)
        /// O valor que está devolvendo a quem chamou.
        case returning(String)
        case failing(String)
    }

    package let id: String
    package let name: String
    package let slots: [(name: String, value: String)]
    /// O que roda quando a chamada acabar, na ordem em que foi pedido: os `defer` do Go.
    package let pending: [String]
    package let state: State

    package init(_ name: String, id: String? = nil, slots: [(name: String, value: String)] = [], pending: [String] = [], state: State = .running) {
        self.id = id ?? name
        self.name = name
        self.slots = slots
        self.pending = pending
        self.state = state
    }
}

/// A pilha de chamadas, com a mais nova em cima: um quadro nasce no topo e sai por ele.
package struct CallStack: View {
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    let frames: [CallFrame]
    let pendingTitle: String?

    /// - frames: da mais velha para a mais nova.
    /// - pendingTitle: o nome da lista de `pending`, como `defer`.
    package init(_ frames: [CallFrame], pendingTitle: String? = nil) {
        self.frames = frames
        self.pendingTitle = pendingTitle
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(lang.t("Call stack", "Pilha de chamadas"))
            VStack(spacing: 6) {
                ForEach(frames.reversed()) { frame in
                    card(frame, top: frame.id == frames.last?.id)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .frame(width: 230 * scale.figureScale, alignment: .leading)
    }

    private func card(_ frame: CallFrame, top: Bool) -> some View {
        let tint = tint(frame.state, top: top)
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: frame.name).font(mono(12.5, .semibold)).foregroundStyle(top ? tint : Theme.text)
            if !frame.slots.isEmpty {
                FlowLayout(spacing: 10) {
                    ForEach(frame.slots, id: \.name) { slot in
                        Text(verbatim: "\(slot.name): \(slot.value)").font(mono(12)).foregroundStyle(Theme.text).fixedSize()
                    }
                }
            }
            if !frame.pending.isEmpty {
                ForEach(Array(frame.pending.enumerated().reversed()), id: \.offset) { index, call in
                    Text(verbatim: "\(pendingTitle.map { $0 + " " } ?? "")\(index + 1): \(call)").font(mono(11)).foregroundStyle(TokenPalette.keyword)
                }
            }
            if let status = status(frame.state) {
                Text(MarkdownText.attributed(status, size: 11.5 * scale.figureScale)).foregroundStyle(top ? tint : Theme.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(top ? tint.opacity(0.14) : .clear, in: shape)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(top ? tint.opacity(0.7) : Theme.hairline))
        .accessibilityElement(children: .combine)
    }

    private func tint(_ state: CallFrame.State, top: Bool) -> Color {
        switch state {
        case .failing: Theme.fail
        case .returning: Theme.pass
        case .running, .waiting: accent
        }
    }

    private func status(_ state: CallFrame.State) -> String? {
        switch state {
        case .running: nil
        case .waiting(let call): lang.t("waiting for `\(call)`", "espera `\(call)`")
        case .returning(let value): lang.t("returns `\(value)`", "devolve `\(value)`")
        case .failing(let why): why
        }
    }

    private func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: weight, design: .monospaced)
    }
}
