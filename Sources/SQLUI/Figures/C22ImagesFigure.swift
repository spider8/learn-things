import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The 13 pages of `accounts` and the WAL below. The first change to each page after a checkpoint
/// puts the whole page in the WAL; the following ones, a tick. Cutting the power in the middle of a
/// write shows what it's for.
struct PageImagesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var story = PageImages(enabled: true)

    var body: some View {
        VStack(spacing: 14) {
            FigureCheck("`full_page_writes`", isOn: Binding { story.enabled } set: { on in
                story = PageImages(enabled: on)
            })
            pages
            wal
            FigureNote(note, reserving: longest, lines: .center).frame(maxWidth: 560)
            FlowLayout(spacing: 8) {
                Button(lang.t("UPDATE a row on every page", "UPDATE em uma linha de cada página")) { change { for page in 0..<PageImages.count { $0.update(page) } } }
                    .disabled(story.accident != nil)
                Button("CHECKPOINT") { change { $0.checkpoint() } }
                    .disabled(story.accident != nil)
                if case .torn = story.accident {
                    Button(lang.t("Restart the server", "Religar o servidor")) { change { $0.recover() } }
                } else {
                    Button(lang.t("Cut the power while writing", "Cortar a energia na gravação")) { change { $0.cutPower() } }
                        .disabled(story.dirty.isEmpty || story.accident != nil)
                }
                Button(lang.t("Start over", "Recomeçar")) { change { $0 = PageImages(enabled: $0.enabled) } }
                    .disabled(story.log.count == 1 && story.accident == nil)
            }
            .buttonStyle(.bordered)
            .figureControls()
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        }
    }

    private func change(_ edit: (inout PageImages) -> Void) { withAnimation(still ? nil : .smooth(duration: 0.35)) { edit(&story) } }

    // MARK: the pages

    private var pages: some View {
        VStack(spacing: 8) {
            HStack(spacing: 14) {
                FigureKey(swatch: .fill(TokenPalette.identifier.opacity(0.75)), text: lang.t("changed in memory", "mudada na memória"))
                FigureKey(swatch: .fill(TokenPalette.identifier.opacity(0.3)), text: lang.t("equal to the file", "igual à do arquivo"))
            }
            FlowLayout(spacing: 6) {
                ForEach(0..<PageImages.count, id: \.self) { page in
                    Button { change { $0.update(page) } } label: { tile(page) }
                        .buttonStyle(.plain)
                        .disabled(story.accident != nil)
                        .help(lang.t("Change a row on this page", "Mudar uma linha desta página"))
                }
            }
        }
    }

    private func tile(_ page: Int) -> some View {
        let s = scale.figureScale, size = CGSize(width: 32 * s, height: 40 * s), shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let tint = TokenPalette.identifier, changed = story.dirty.contains(page)
        let hurt = switch story.accident { case .torn(let at), .refused(let at): at == page; default: false }
        let mended = story.accident == .repaired(page)
        return VStack(spacing: 3) {
            ZStack {
                if hurt {
                    VStack(spacing: 0) { tint.opacity(0.75); Stripes(tint: Theme.fail) }
                } else {
                    tint.opacity(changed ? 0.75 : 0.3)
                }
                if mended { Image(systemName: "checkmark").accessibilityRemoveTraits(.isSelected).font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .bold)).foregroundStyle(.white) }
            }
            .frame(width: size.width, height: size.height)
            .clipShape(shape)
            .overlay(shape.strokeBorder(hurt ? Theme.fail : mended ? Theme.pass : tint.opacity(0.6), lineWidth: hurt || mended ? 2 : 1))
            Text("\(page)").font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced)).foregroundStyle(Theme.secondary)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Page \(page)", "Página \(page)"))
        .accessibilityValue(hurt ? lang.t("torn", "rasgada") : mended ? lang.t("repaired", "consertada") : changed ? lang.t("changed in memory", "mudada na memória") : lang.t("equal to the file", "igual à do arquivo"))
    }

    // MARK: the WAL

    /// How many records fit in the strip: the oldest leave on the left.
    private static let visible = 44

    private var wal: some View {
        let s = scale.figureScale, tall = 34 * s
        return VStack(spacing: 6) {
            HStack(spacing: 12) {
                FigureTitle("WAL: \(size(story.bytes))", color: Theme.secondary).contentTransition(.numericText())
                FigureKey(swatch: .fill(Theme.warn.opacity(0.75)), text: lang.many(story.images, "page image", "page images", "imagem de página", "imagens de página"))
                FigureKey(swatch: .fill(Theme.secondary), text: lang.many(story.records, "record", "records", "registro", "registros"))
            }
            HStack(spacing: 1.5) {
                ForEach(Array(story.log.enumerated().suffix(Self.visible)), id: \.offset) { _, entry in
                    switch entry {
                    case .checkpoint:
                        Image(systemName: "flag.fill").font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.warn).frame(width: 12 * s)
                    case .image: RoundedRectangle(cornerRadius: 2).fill(Theme.warn.opacity(0.75)).frame(width: 9 * s, height: tall)
                    case .record: Rectangle().fill(Theme.secondary).frame(width: 1.5, height: tall)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: 344 * s, minHeight: tall + 8, maxHeight: tall + 8, alignment: .leading)
            .clipped()
            .padding(.horizontal, 8)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .accessibilityHidden(true)
        }
    }

    private func size(_ bytes: Int) -> String {
        bytes < 1_024 ? "\(bytes) B" : "\(lang.number(Int((Double(bytes) / 1_024).rounded()))) kB"
    }

    // MARK: text

    private var longest: [String] {
        [opening, torn(12), repaired(12), refused(12), first, again, without]
    }

    private var opening: String {
        lang.t("A checkpoint has just ended: the 13 pages are equal in memory and in the file. Change a page, change it again and compare what each one put in the WAL.",
               "Um checkpoint acabou de terminar: as 13 páginas são iguais na memória e no arquivo. Mude uma página, mude de novo e compare o que cada vez pôs no WAL.")
    }

    private var first: String {
        lang.t("The first change of a page since the checkpoint: the record goes with the page inside, about 8 kB. Change the same one again.",
               "A primeira mudança de uma página desde o checkpoint: o registro vai com a página dentro, uns 8 kB. Mude a mesma de novo.")
    }

    private var again: String {
        lang.t("This page already has an image since the checkpoint: only the record goes, 72 bytes. Another `CHECKPOINT` makes the next change expensive again.",
               "Esta página já tem imagem desde o checkpoint: vai só o registro, de 72 bytes. Outro `CHECKPOINT` faz a próxima mudança voltar a ser cara.")
    }

    private var without: String {
        lang.t("With `full_page_writes` off, each change costs 72 bytes, always. See what is lost: cut the power during the write.",
               "Com `full_page_writes` desligado, cada mudança custa 72 bytes, sempre. Veja o que se perde: corte a energia durante a gravação.")
    }

    private func torn(_ page: Int) -> String {
        lang.t("The power went out with page \(page) half written: the top is new, the bottom is old, and the checksum doesn't match. Can the WAL fix it?",
               "A energia acabou com a página \(page) gravada pela metade: em cima está nova, embaixo está velha, e o checksum não bate. O WAL conserta?")
    }

    private func repaired(_ page: Int) -> String {
        lang.t("The redo doesn't even read page \(page) from the file: it puts the WAL image in its place and applies the later records on top. The server opens.",
               "O redo nem lê a página \(page) do arquivo: põe a imagem do WAL no lugar e aplica os registros seguintes por cima. O servidor abre.")
    }

    private func refused(_ page: Int) -> String {
        lang.t("The redo needs page \(page) to apply a 72-byte record, and what it reads is broken: `invalid page in block \(page)`. The recovery stops there, and the server doesn't open.",
               "O redo precisa da página \(page) para aplicar um registro de 72 bytes, e o que lê está quebrado: `invalid page in block \(page)`. A recuperação para aí, e o servidor não abre.")
    }

    private var note: String {
        switch story.accident {
        case .torn(let page): return torn(page)
        case .repaired(let page): return repaired(page)
        case .refused(let page): return refused(page)
        case nil: break
        }
        switch story.log.last {
        case .image: return first
        case .record: return story.enabled ? again : without
        default: return opening
        }
    }
}
