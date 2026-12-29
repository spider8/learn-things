import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Seis vagas do buffer pool em círculo e o ponteiro que escolhe quem sai. A pessoa pede páginas de uma
/// tabela grande, ou uma que já está no pool, e liga o anel para ver a diferença.
struct ClockSweepFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var pool = ClockSweep()
    @State private var ring = false
    /// Os graus do ponteiro, sem voltar para trás ao passar da última vaga.
    @State private var turns = 0

    var body: some View {
        VStack(spacing: 14) {
            FigureToggle(title: lang.t("The scan uses a ring of 2 buffers", "A varredura usa um anel de 2 buffers"), isOn: Binding { ring } set: { on in
                ring = on
                restart()
            })
            circle
            FlowLayout(spacing: 8) {
                Button(lang.t("Read page \(pool.scanned) of grande", "Ler a página \(pool.scanned) de grande")) { read(1) }
                Button(lang.t("Read 8 more", "Ler mais 8")) { read(8) }
                Button(lang.t("Start over", "Recomeçar")) { change { restart() } }.disabled(pool == ClockSweep())
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            FigureNote(note, reserving: longest, lines: .center).frame(maxWidth: 560)
        }
    }

    private func restart() {
        pool = ClockSweep()
        turns = 0
    }

    private func change(_ edit: () -> Void) { withAnimation(still ? nil : .smooth(duration: 0.5), edit) }

    private func read(_ pages: Int) {
        change {
            for _ in 0..<pages {
                pool.scan(ring: ring)
                if case .replaced(_, _, let passed, _) = pool.last { turns += passed.count + 1 }
            }
        }
    }

    // MARK: o círculo

    private var circle: some View {
        let s = scale.figureScale, size = CGSize(width: 330 * s, height: 262 * s), tile = CGSize(width: 112 * s, height: 54 * s)
        return ZStack {
            Circle().strokeBorder(Theme.hairline, lineWidth: 1).frame(width: 96 * s, height: 96 * s)
            Capsule().fill(Theme.text).frame(width: 3, height: 38 * s).offset(y: -19 * s)
                .rotationEffect(.degrees(Double(turns) * 60))
            Circle().fill(Theme.text).frame(width: 9 * s, height: 9 * s)
            ForEach(pool.buffers.indices, id: \.self) { i in
                let angle = Double(i) * .pi / 3
                Button { change { pool.touch(i) } } label: { buffer(i, size: tile) }
                    .buttonStyle(.plain)
                    .help(lang.t("Ask for this page again", "Pedir esta página de novo"))
                    .offset(x: sin(angle) * (size.width - tile.width) / 2 * 1.155, y: -cos(angle) * (size.height - tile.height) / 2)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func buffer(_ index: Int, size: CGSize) -> some View {
        let s = scale.figureScale, buffer = pool.buffers[index], shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let tint = buffer.scanned ? Theme.warn : TokenPalette.identifier
        let fresh = switch pool.last {
        case .hit(let slot), .replaced(let slot, _, _, _), .recycled(let slot, _): slot == index
        case nil: false
        }
        return VStack(spacing: 6) {
            HStack(spacing: 4) {
                Text(buffer.page).fontWeight(.medium).foregroundStyle(Theme.text)
                if buffer.dirty { Image(systemName: "pencil").foregroundStyle(Theme.warn) }
            }
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
            HStack(spacing: 3) {
                ForEach(0..<ClockSweep.most, id: \.self) { point in
                    Circle().fill(tint.opacity(point < buffer.usage ? 0.95 : 0))
                        .overlay(Circle().strokeBorder(tint.opacity(point < buffer.usage ? 0 : 0.35)))
                        .frame(width: 7 * s, height: 7 * s)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .background(tint.opacity(0.14), in: shape)
        .background(Theme.panel, in: shape)
        .overlay(shape.strokeBorder(tint.opacity(fresh ? 1 : 0.45), lineWidth: fresh ? 2 : 1))
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Buffer \(index), page \(buffer.page)", "Buffer \(index), página \(buffer.page)"))
        .accessibilityValue(lang.t("usage count \(buffer.usage)", "usage_count \(buffer.usage)") + (buffer.dirty ? lang.t(", dirty", ", suja") : "") + (pool.hand == index ? lang.t(", the hand is here", ", o ponteiro está aqui") : ""))
        .accessibilityAddTraits(.isButton)
    }

    // MARK: textos

    private var opening: String {
        lang.t("The dots are the `usage_count`, and the pencil marks a dirty page. Read a page of `grande` and say who leaves. Tapping a page asks for it again.",
               "Os pontos são o `usage_count`, e o lápis marca uma página suja. Leia uma página de `grande` e diga quem sai. Tocar numa página é pedi-la de novo.")
    }

    private var longest: [String] {
        [opening, replaced("contas_pkey 3", passed: 6, wrote: false), replaced("pedidos 3", passed: 5, wrote: true), recycled("grande 21")]
    }

    private func replaced(_ page: String, passed: Int, wrote: Bool) -> String {
        let walk = switch passed {
        case 0: lang.t("The hand was already on a page with no points.", "O ponteiro já estava numa página sem pontos.")
        case 1: lang.t("The hand took a point from one page.", "O ponteiro tirou um ponto de uma página.")
        default: lang.t("The hand took a point from \(passed) pages.", "O ponteiro tirou um ponto de \(passed) páginas.")
        }
        let exit = wrote
            ? lang.t("`\(page)` leaves, and it was dirty: before that, the WAL and then the page went to the disk.", "`\(page)` sai, e estava suja: antes disso, o WAL e depois a página foram para o disco.")
            : lang.t("`\(page)` leaves without writing anything.", "`\(page)` sai sem gravar nada.")
        return walk + " " + exit + " " + left
    }

    private func recycled(_ page: String) -> String {
        lang.t("The ring is full: the scan replaces its own oldest page, `\(page)`, and the hand doesn't move.",
               "O anel está cheio: a varredura troca a própria página mais velha, `\(page)`, e o ponteiro não anda.") + " " + left
    }

    private var left: String {
        switch pool.survivors {
        case 0: lang.t("None of the six original pages is left.", "Das seis páginas do começo, não resta nenhuma.")
        case 1: lang.t("Of the six original pages, one is left.", "Das seis páginas do começo, resta uma.")
        default: lang.t("Of the six original pages, \(pool.survivors) are left.", "Das seis páginas do começo, restam \(pool.survivors).")
        }
    }

    private var note: String {
        switch pool.last {
        case nil: opening
        case .hit(let slot):
            pool.buffers[slot].usage == ClockSweep.most
                ? lang.t("A hit. `\(pool.buffers[slot].page)` is at 5, the maximum: it survives five passes of the hand.", "Um acerto. `\(pool.buffers[slot].page)` está em 5, o máximo: aguenta cinco passagens do ponteiro.")
                : lang.t("A hit: `\(pool.buffers[slot].page)` gains a point and nothing is read.", "Um acerto: `\(pool.buffers[slot].page)` ganha um ponto e nada é lido.")
        case .replaced(_, let page, let passed, let wrote): replaced(page, passed: passed.count, wrote: wrote)
        case .recycled(_, let page): recycled(page)
        }
    }
}
