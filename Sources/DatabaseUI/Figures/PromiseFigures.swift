import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// O que falha quando um programa guarda tudo num arquivo reescrito inteiro.
enum PromiseFigures: String, FigureGroup {
    case json = "json-file-breaks"

    var body: some View { JSONFileFigure() }
}

/// O arquivo de contas da figura, linha por linha, e o corte que a queda de energia deixa.
nonisolated enum AccountsFile {
    static func lines(ana: Int) -> [String] { ["{", "\"ana\": \(ana),", "\"bia\": 50,", "\"leo\": 70", "}"] }
    static let whole = lines(ana: 100).joined(separator: "\n")
    /// As linhas que chegaram ao disco; a última parou no meio.
    static let cut = ["{", "\"ana\": 90,", "\"bi"]
}

private struct JSONFileFigure: View {
    private enum Failure: Hashable { case crash, race, cost }
    @Environment(\.appLanguage) private var lang
    @State private var failure = Failure.crash

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Failure", "Falha"), selection: $failure, options: [
                (.crash, lang.t("The power goes out", "A luz acaba")),
                (.race, lang.t("Two programs", "Dois programas")),
                (.cost, lang.t("One row changes", "Uma linha muda")),
            ])
            switch failure {
            case .crash: steps(crashNotes, crash, height: 176)
            case .race: steps(raceNotes, race, height: 150)
            case .cost: costBars
            }
        }
    }

    private func steps(_ notes: [String], _ scene: @escaping (Int) -> StageScene, height: CGFloat) -> some View {
        FigureSteps(notes: notes, pace: .milliseconds(2300)) { step in
            StageView(scene: scene(step), size: CGSize(width: 360, height: height), growth: 1.3, spoken: notes[step].replacing("**", with: ""))
        }
    }

    // MARK: A queda no meio

    private var crashNotes: [String] {
        [
            lang.t("The file has three accounts, and the program has them in memory. It takes 10 from Ana.", "O arquivo tem três contas, e o programa as tem na memória. Ele tira 10 da Ana."),
            lang.t("`writeFile` opens the file and cuts it down to **zero bytes**. The only copy left is the one in memory.", "O `writeFile` abre o arquivo e o corta para **zero bytes**. A única cópia que resta é a da memória."),
            lang.t("The new content starts to arrive, from the beginning.", "O conteúdo novo começa a chegar, do começo."),
            lang.t("The power goes out. Memory is empty, and the file stops in the middle of a word: **no parser accepts it**, and the three accounts are lost.", "A luz acaba. A memória se esvazia, e o arquivo para no meio de uma palavra: **nenhum parser o aceita**, e as três contas se perderam."),
        ]
    }

    private func crash(_ step: Int) -> StageScene {
        var scene = StageScene()
        let memory = CGRect(x: 4, y: 22, width: 152, height: 128), disk = CGRect(x: 204, y: 22, width: 152, height: 128)
        scene.boxes = [
            .init(id: "memory", rect: memory, tint: TokenPalette.keyword, look: step == 3 ? .empty : .plain, title: lang.t("program, in memory", "programa, na memória")),
            .init(id: "disk", rect: disk, tint: step == 3 ? Theme.fail : PagePalette.cells, look: step == 1 ? .empty : .plain, title: lang.t("file, on the disk", "arquivo, no disco")),
        ]
        func line(_ i: Int, in box: CGRect) -> CGRect { CGRect(x: box.minX + 10, y: box.minY + 7 + CGFloat(i) * 23, width: box.width - 20, height: 21) }
        let new = AccountsFile.lines(ana: 90)
        if step < 3 {
            for i in new.indices { scene.chips.append(.init(id: "memory\(i)", text: new[i], rect: line(i, in: memory), tint: TokenPalette.keyword, look: i == 1 ? .fresh : .plain)) }
        }
        if step == 0 {
            for (i, text) in AccountsFile.lines(ana: 100).enumerated() { scene.chips.append(.init(id: "old\(i)", text: text, rect: line(i, in: disk), tint: PagePalette.cells)) }
        }
        // Cada linha gravada nasce em cima da que está na memória e anda até o arquivo.
        for i in AccountsFile.cut.indices where step > 0 {
            let arrived = step > 1
            scene.chips.append(.init(id: "new\(i)", text: arrived ? AccountsFile.cut[i] : "", rect: line(i, in: arrived ? disk : memory), tint: arrived ? PagePalette.cells : .clear, look: arrived && i == 1 ? .fresh : .plain))
        }
        scene.labels = [
            .init(id: "bytes", text: [lang.t("whole", "inteiro"), "0 bytes", lang.t("being written", "sendo gravado"), lang.t("invalid JSON", "JSON inválido")][step], at: CGPoint(x: disk.midX, y: 163), tint: step == 3 || step == 1 ? Theme.fail : Theme.secondary),
        ]
        if step == 3 { scene.labels.append(.init(id: "off", text: lang.t("nothing", "nada"), at: CGPoint(x: memory.midX, y: memory.midY), tint: Theme.tertiary)) }
        return scene
    }

    // MARK: Dois programas

    private var raceNotes: [String] {
        [
            lang.t("Ana has 100. Both programs read the file, and each one has its own copy.", "A Ana tem 100. Os dois programas leem o arquivo, e cada um fica com a sua cópia."),
            lang.t("Program A deposits 10 into its copy; program B deposits 20 into its own. Neither knows about the other.", "O programa A soma 10 na cópia dele; o B soma 20 na sua. Nenhum sabe do outro."),
            lang.t("A writes the whole file: 110.", "O A grava o arquivo inteiro: 110."),
            lang.t("B writes the whole file on top: **120**. It should be 130. A's 10 are gone, and nobody got an error.", "O B grava o arquivo inteiro por cima: **120**. Deviam ser 130. Os 10 do A sumiram, e ninguém recebeu um erro."),
        ]
    }

    private func race(_ step: Int) -> StageScene {
        var scene = StageScene()
        let a = CGRect(x: 4, y: 22, width: 104, height: 48), b = CGRect(x: 252, y: 22, width: 104, height: 48), disk = CGRect(x: 124, y: 84, width: 112, height: 46)
        func slot(_ box: CGRect) -> CGRect { box.insetBy(dx: 9, dy: 10) }
        scene.boxes = [
            .init(id: "a", rect: a, tint: TokenPalette.keyword, title: lang.t("program A", "programa A")),
            .init(id: "b", rect: b, tint: TokenPalette.string, title: lang.t("program B", "programa B")),
            .init(id: "disk", rect: disk, tint: step == 3 ? Theme.fail : PagePalette.cells, title: lang.t("file", "arquivo")),
        ]
        let mine = step == 0 ? 100 : 110, other = step == 0 ? 100 : 120
        scene.chips = [
            .init(id: "copyA", text: "\"ana\": \(mine)", rect: slot(a), tint: TokenPalette.keyword, look: step == 1 ? .fresh : .plain),
            .init(id: "copyB", text: "\"ana\": \(other)", rect: slot(b), tint: TokenPalette.string, look: step == 1 ? .fresh : .plain),
        ]
        if step < 2 { scene.chips.append(.init(id: "file", text: "\"ana\": 100", rect: slot(disk), tint: PagePalette.cells)) }
        if step >= 1 {
            // Antes de sair, a cópia que vai para o disco está escondida atrás da que o programa tem.
            scene.chips.append(.init(id: "writeA", text: step == 2 ? "\"ana\": 110" : "", rect: slot(step >= 2 ? disk : a), tint: step == 2 ? TokenPalette.keyword : .clear, look: step == 2 ? .fresh : .plain))
            scene.chips.append(.init(id: "writeB", text: step == 3 ? "\"ana\": 120" : "", rect: slot(step == 3 ? disk : b), tint: step == 3 ? TokenPalette.string : .clear, look: step == 3 ? .fresh : .plain))
        }
        if step == 1 {
            scene.labels = [.init(id: "plusA", text: "+ 10", at: CGPoint(x: a.midX, y: 80), tint: TokenPalette.keyword), .init(id: "plusB", text: "+ 20", at: CGPoint(x: b.midX, y: 80), tint: TokenPalette.string)]
        }
        if step == 3 { scene.labels = [.init(id: "right", text: lang.t("it should be 130", "deviam ser 130"), at: CGPoint(x: disk.midX, y: 141), tint: Theme.fail)] }
        return scene
    }

    // MARK: O custo de uma linha

    private var costBars: some View {
        VStack(spacing: 12) {
            cost(lang.t("Rewriting the JSON file", "Reescrever o arquivo JSON"), "100 MB", fraction: 1, tint: Theme.fail)
            cost(lang.t("Writing the page of the row", "Gravar a página da linha"), "4\(lang == .pt ? "." : ",")096 bytes", fraction: 4096 / 100_000_000, tint: Theme.pass)
            FigureNote(lang.t("One row of 100 bytes changes in a table of a million. The second bar is thinner than a pixel, so it is drawn wider than it should be: it is one part in 24 thousand of the first.",
                              "Uma linha de 100 bytes muda numa tabela de um milhão. A segunda barra seria mais fina que um pixel, então está desenhada maior do que devia: ela é uma parte em 24 mil da primeira."), lines: .center)
        }
        .frame(maxWidth: 480)
    }

    private func cost(_ name: String, _ value: String, fraction: CGFloat, tint: Color) -> some View {
        VStack(spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                FigureNote(name)
                Spacer(minLength: 8)
                FigureTitle(value).fixedSize()
            }
            GeometryReader { proxy in
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(tint.opacity(0.75)).frame(width: max(proxy.size.width * fraction, 1.5))
            }
            .frame(height: 22)
        }
        .accessibilityElement(children: .combine)
    }
}
