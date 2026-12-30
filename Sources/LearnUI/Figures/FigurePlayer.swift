import LearnCore
import SwiftUI

/// O transporte de uma figura que anda em passos: reproduzir, recomeçar, voltar, avançar e a régua.
package struct FigurePlayer: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Binding var step: Int
    let count: Int
    let pace: Duration
    @State private var playing = false

    /// - pace: quanto cada passo fica na tela ao reproduzir.
    package init(step: Binding<Int>, count: Int, pace: Duration = .milliseconds(1500)) {
        _step = step
        self.count = count
        self.pace = pace
    }

    package var body: some View {
        HStack(spacing: 10) {
            // No painel de um checkpoint o rótulo não cabe, e o botão fica só com o símbolo. A escolha é só do botão, que
            // mede sempre o mesmo. Um `ControlGroup` cresce um ponto depois de criado: com ele dentro das duas opções, numa
            // largura exata uma cabia ao nascer e deixava de caber ao assentar, e as duas se revezavam até o app cair.
            ViewThatFits(in: .horizontal) {
                play(titled: true)
                play(titled: false)
            }
            .layoutPriority(1)
            ControlGroup {
                jump(lang.t("Back to start", "Voltar ao início"), "backward.end.fill", to: 0)
                jump(lang.t("Previous step", "Passo anterior"), "backward.frame.fill", to: step - 1)
                jump(lang.t("Next step", "Próximo passo"), "forward.frame.fill", to: step + 1)
            }
            .fixedSize()
            Slider(value: Binding(get: { Double(step) }, set: { go(Int($0.rounded())) }), in: 0...Double(max(1, count - 1)), step: 1)
                .labelsHidden()
                .frame(minWidth: 60, idealWidth: 80, maxWidth: 260)
                .accessibilityLabel(lang.t("Step", "Passo"))
                .accessibilityValue(lang.t("\(step + 1) of \(count)", "\(step + 1) de \(count)"))
            Text("\(step + 1)/\(count)")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(Theme.secondary)
                .fixedSize()
        }
        .figureControls()
        .task(id: playing) {
            guard playing else { return }
            if step >= count - 1 { step = 0 }
            while playing, !Task.isCancelled {
                try? await Task.sleep(for: pace)
                guard playing, !Task.isCancelled else { return }
                if step < count - 1 { step += 1 }
                if step >= count - 1 { playing = false }
            }
        }
        .onChange(of: count) { playing = false }
    }

    private func play(titled: Bool) -> some View {
        Button { playing.toggle() } label: {
            // Os dois rótulos ocupam o mesmo lugar: o botão não muda de largura ao tocar.
            ZStack {
                label(lang.t("Pause", "Pausar"), "pause.fill", titled).opacity(playing ? 1 : 0)
                label(lang.t("Play", "Reproduzir"), "play.fill", titled).opacity(playing ? 0 : 1)
            }
            .fixedSize()
        }
        .help(playing ? lang.t("Pause", "Pausar") : lang.t("Play", "Reproduzir"))
        .accessibilityLabel(playing ? lang.t("Pause", "Pausar") : lang.t("Play", "Reproduzir"))
    }

    @ViewBuilder private func label(_ title: String, _ symbol: String, _ titled: Bool) -> some View {
        if titled { Label(title, systemImage: symbol) } else { Image(systemName: symbol) }
    }

    private func jump(_ title: String, _ symbol: String, to target: Int) -> some View {
        Button { go(target) } label: { Image(systemName: symbol) }
            .help(title)
            .accessibilityLabel(title)
            .disabled(!(0..<count).contains(target) || target == step)
    }

    private func go(_ target: Int) {
        playing = false
        step = min(max(target, 0), count - 1)
    }
}

extension EnvironmentValues {
    /// O passo em que as figuras param numa foto de teste; no app é sempre `nil`.
    @Entry package var figureStep: Int?
    /// A opção em que cada seletor da figura abre, a contar de 0. Só os testes e as fotos usam.
    @Entry package var figureChoice: Int?
    /// A figura enche a altura que lhe derem, com a sobra entre o desenho e a nota.
    @Entry package var figureFills = false
}

/// Uma figura que conta um processo em passos: o desenho do passo, o que ele mostra e o transporte.
/// Trocar o exemplo da figura pede um `.id(exemplo)`, que recomeça do primeiro passo.
package struct FigureSteps<Drawing: View>: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @Environment(\.figureFills) private var fills
    @State private var step: Int
    let notes: [String]
    let tallest: [Int]
    let pace: Duration
    let drawing: (Int) -> Drawing

    /// - notes: uma por passo, em Markdown; a altura da maior fica reservada, e os botões não descem.
    /// - tallest: os passos de desenho mais alto, se a altura muda: o espaço deles também fica reservado.
    package init(notes: [String], tallest: [Int] = [], start: Int = 0, pace: Duration = .milliseconds(1500), @ViewBuilder drawing: @escaping (Int) -> Drawing) {
        self.notes = notes
        self.tallest = tallest
        self.pace = pace
        self.drawing = drawing
        _step = State(initialValue: start)
    }

    private var current: Int { min(photographed ?? step, notes.count - 1) }

    package var body: some View {
        VStack(spacing: 14) {
            ZStack(alignment: .top) {
                ForEach(tallest, id: \.self) { drawing($0).hidden().accessibilityHidden(true) }
                drawing(current)
            }
            .frame(maxHeight: fills ? .infinity : nil, alignment: .top)
            .animation(still ? nil : .smooth(duration: 0.45), value: step)
            .environment(\.figureNote, notes[current])
            FigureNote(notes[current], reserving: notes, lines: .center)
                .frame(maxWidth: 560)
                .accessibilityAddTraits(.updatesFrequently)
            FigurePlayer(step: Binding(get: { current }, set: { step = $0 }), count: notes.count, pace: pace)
        }
    }
}

/// Uma troca de mensagens que se reproduz: cada passo manda a mensagem seguinte e diz o que ela muda.
package struct LanePlayer: View {
    let lanes: [String]
    let events: [LaneEvent]
    let notes: [String]
    let stops: [Int]

    /// - notes: uma por passo.
    /// - stops: o índice do último acontecimento à vista em cada passo. Sem ele, um por passo.
    package init(lanes: [String], events: [LaneEvent], notes: [String], stops: [Int]? = nil) {
        self.lanes = lanes
        self.events = events
        self.notes = notes
        self.stops = stops ?? Array(events.indices)
        assert(self.stops.count == notes.count, "uma nota por passo")
    }

    package var body: some View {
        FigureSteps(notes: notes) { step in
            LaneDiagram(lanes: lanes, events: events, reached: stops[step])
        }
    }
}
