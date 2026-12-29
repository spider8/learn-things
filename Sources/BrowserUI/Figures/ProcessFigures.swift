import LearnCore
import LearnUI
import SwiftUI

/// Os processos de um navegador.
enum ProcessFigures: String, FigureGroup {
    case browserProcesses = "browser-processes"

    var body: some View { BrowserProcessesFigure() }
}

/// Que processo cuida de cada site numa janela com duas abas, a primeira com um `iframe` de outro site.
struct BrowserProcesses {
    enum Site: CaseIterable {
        case news, ads, bank

        func name(_ lang: AppLanguage) -> String {
            switch self {
            case .news: lang.t("news.test", "jornal.test")
            case .ads: lang.t("ads.test", "anuncio.test")
            case .bank: lang.t("bank.test", "banco.test")
            }
        }
    }

    /// O isolamento de sites do Chrome. O WebKit deixa um `iframe` no processo da página que o contém.
    let isolated: Bool

    var content: [[Site]] { isolated ? [[.news], [.ads], [.bank]] : [[.news, .ads], [.bank]] }

    /// O que sai do ar quando o processo do site trava.
    func lost(with site: Site?) -> [Site] { content.first { site.map($0.contains) ?? false } ?? [] }
}

private struct BrowserProcessesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var isolated = false
    @State private var crashed: BrowserProcesses.Site? = .ads

    var body: some View {
        let processes = BrowserProcesses(isolated: isolated), lost = processes.lost(with: crashed)
        VStack(spacing: 16) {
            FlowLayout(spacing: 14) {
                FigurePicker(label: lang.t("Browser", "Navegador"), selection: $isolated, options: [(false, "WebKit"), (true, "Chrome")])
                FigurePicker(label: lang.t("Crash", "Travar"), selection: $crashed, options: [(nil, lang.t("nothing crashes", "nada trava"))]
                    + BrowserProcesses.Site.allCases.map { ($0, $0.name(lang)) })
            }
            FlowLayout(spacing: 16) {
                tab(lang.t("tab 1", "aba 1"), .news, frame: .ads, lost)
                tab(lang.t("tab 2", "aba 2"), .bank, frame: nil, lost)
            }
            VStack(spacing: 8) {
                FigureTitle(lang.t("processes", "processos")).fixedSize()
                FlowLayout(spacing: 8) {
                    fixed(lang.t("interface", "interface"), "macwindow")
                    fixed(lang.t("network", "rede"), "network")
                    fixed("GPU", "display")
                }
                FlowLayout(spacing: 8) {
                    ForEach(processes.content, id: \.self) { sites in
                        content(sites, down: lost == sites)
                    }
                }
            }
            FigureNote(note(processes, crashed), reserving: notes, lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.4), value: isolated)
        .animation(still ? nil : .smooth(duration: 0.4), value: crashed)
    }

    private func tab(_ name: String, _ site: BrowserProcesses.Site, frame: BrowserProcesses.Site?, _ lost: [BrowserProcesses.Site]) -> some View {
        let down = lost.contains(site), shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                PageLabel(name, size: 11, strong: true)
                PageLabel(site.name(lang), color: down ? Theme.fail : site.ink, size: 11, mono: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Theme.text.opacity(0.07))
            ZStack {
                if down {
                    crash
                } else {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 7) {
                            Capsule().fill(site.ink).frame(width: 74, height: 8)
                            ForEach([96, 88, 92, 60] as [CGFloat], id: \.self) { Capsule().fill(Theme.text.opacity(0.2)).frame(width: $0, height: 4) }
                        }
                        if let frame {
                            VStack(spacing: 4) {
                                if lost.contains(frame) {
                                    crash
                                } else {
                                    Image(systemName: "megaphone.fill").font(.system(size: 17)).foregroundStyle(frame.ink)
                                    PageLabel("iframe", size: 10, mono: true)
                                }
                            }
                            .frame(width: 92, height: 62)
                            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(lost.contains(frame) ? Theme.fail : frame.ink, style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])))
                        }
                    }
                }
            }
            .frame(height: 88)
            .frame(maxWidth: .infinity)
        }
        .frame(width: 252)
        .clipShape(shape)
        .overlay(shape.strokeBorder(down ? Theme.fail : Theme.hairline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(site.name(lang)), " + (down ? lang.t("crashed", "travada") : lang.t("working", "funcionando")))
    }

    private var crash: some View {
        VStack(spacing: 4) {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 17)).foregroundStyle(Theme.fail)
            PageLabel(lang.t("crashed", "travou"), color: Theme.fail, size: 11, strong: true)
        }
    }

    private func fixed(_ name: String, _ symbol: String) -> some View {
        Label { PageLabel(name, size: 12) } icon: { Image(systemName: symbol).foregroundStyle(Theme.secondary) }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Theme.text.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Theme.hairline))
    }

    /// Um processo de conteúdo, com a caixa de areia em volta.
    private func content(_ sites: [BrowserProcesses.Site], down: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return VStack(alignment: .leading, spacing: 5) {
            Label { PageLabel(lang.t("content", "conteúdo"), color: down ? Theme.fail : Theme.secondary, size: 11.5, strong: true) } icon: {
                Image(systemName: down ? "xmark.octagon.fill" : "lock.fill").font(.system(size: 11)).foregroundStyle(down ? Theme.fail : Theme.secondary)
            }
            HStack(spacing: 5) {
                ForEach(sites, id: \.self) { site in
                    PageLabel(site.name(lang), color: down ? Theme.tertiary : Theme.text, size: 11, mono: true)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(site.ink.opacity(down ? 0.06 : 0.2), in: RoundedRectangle(cornerRadius: 4))
                }
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background((down ? Theme.fail : Theme.text).opacity(0.06), in: shape)
        .overlay(shape.strokeBorder(down ? Theme.fail : Theme.secondary, style: StrokeStyle(lineWidth: 1.3, dash: [5, 3])))
        .accessibilityElement(children: .combine)
    }

    private var notes: [String] {
        [false, true].flatMap { isolated in ([nil] + BrowserProcesses.Site.allCases).map { note(BrowserProcesses(isolated: isolated), $0) } }
    }

    private func note(_ processes: BrowserProcesses, _ site: BrowserProcesses.Site?) -> String {
        guard let site else {
            return processes.isolated
                ? lang.t("One content process per site, even for a frame inside another page.", "Um processo de conteúdo por site, até para um quadro dentro de outra página.")
                : lang.t("One content process per tab. The frame from another site lives in the process of the page around it.", "Um processo de conteúdo por aba. O quadro de outro site mora no processo da página em volta.")
        }
        let lost = processes.lost(with: site)
        if lost.count > 1 {
            return lang.t("The page and the frame share a process, and go down together. The other tab does not notice.", "A página e o quadro dividem o processo, e caem juntos. A outra aba nem percebe.")
        }
        return site == .ads
            ? lang.t("Only the frame goes down. The page around it stays up, and its memory was never in the same process.", "Só o quadro cai. A página em volta continua de pé, e a memória dela nunca esteve no mesmo processo.")
            : lang.t("Only \(site.name(lang)) goes down.", "Só \(site.name(lang)) cai.")
    }
}

private extension BrowserProcesses.Site {
    var ink: Color {
        switch self {
        case .news: EngineInk.html
        case .ads: EngineInk.paint
        case .bank: EngineInk.layout
        }
    }
}
