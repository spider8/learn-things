import LearnCore
import LearnUI
import PieceCore
import SwiftUI

/// O que um curso de peças dá às telas dos checkpoints e das leituras. O `CourseModel` do curso o
/// implementa; as telas leem tudo por aqui, e o que é só do curso (a fita do Reassembler, "Ver na
/// rede", o laboratório) entra pelos encaixes.
@MainActor
package protocol PieceCourse: AnyObject {
    var language: AppLanguage { get }
    var progress: PieceProgressStore { get }
    /// O diário de estudo, que também diz qual é o curso (o escopo do Explicar, o `ErrorReport`).
    var study: CourseStudy { get }
    var pieces: PieceRunner { get }
    /// As partes, na ordem da barra lateral.
    var parts: [PiecePart] { get }
    /// A leitura aberta agora.
    var currentReading: Reading? { get }
    /// O checkpoint aberto agora.
    var currentCheckpoint: Checkpoint? { get }
    /// A seção da leitura aberta para onde rolar: do índice do painel, do `-anchor` ou da busca.
    var readingJump: String? { get set }

    func session(_ checkpoint: Checkpoint) -> CheckpointSession
    func openCheckpoint(_ id: String)
    func openReading(_ id: String)

    /// Uma ação a mais na barra e no menu do checkpoint, depois de "Mostrar a solução".
    func extraAction(for checkpoint: Checkpoint) -> PieceAction?
    /// O atalho no painel de uma leitura: o laboratório da parte, ou a tela que o texto dela usa.
    func practice(for reading: Reading) -> PieceAction?
    /// O desenho do curso acima dos passos de um teste (o `view` do checkpoint), no passo `step`,
    /// que é o último com uma foto até o passo escolhido.
    func picture(for checkpoint: Checkpoint, run: TestResult, step: Int, scale: CGFloat) -> StepPicture?
    /// Debaixo dos nomes que o arquivo do aluno define, no painel do checkpoint: o que o resto
    /// dos testes usa.
    var referenceNote: String { get }
}

/// Uma parte do curso: as leituras e as peças que vêm depois delas.
package struct PiecePart {
    package var book: CheckpointBook
    package var readings: [Reading]
    /// O nome das leituras da parte, no sobrescrito delas ("Fundamentos").
    package var readingsTitle: String
    /// No fim da última leitura, a frase que chama para a primeira peça e o rótulo do cartão.
    package var readingsEnd: String
    package var startLabel: String
    /// Debaixo do resumo dos testes quando a última peça da parte passa.
    package var finished: String
    /// "Experimente", no painel das leituras da parte.
    package var lab: PieceAction?
    /// Uma parte a mais, fora do caminho do curso: acabar a parte anterior não leva a ela.
    package var isOptional: Bool

    package init(book: CheckpointBook, readings: [Reading], readingsTitle: String, readingsEnd: String, startLabel: String,
                 finished: String, lab: PieceAction?, isOptional: Bool = false) {
        self.book = book
        self.readings = readings
        self.readingsTitle = readingsTitle
        self.readingsEnd = readingsEnd
        self.startLabel = startLabel
        self.finished = finished
        self.lab = lab
        self.isOptional = isOptional
    }
}

/// O passo depois de uma peça resolvida, no resumo dos testes.
package enum PieceNextStep {
    case piece(Checkpoint)
    /// A parte acabou, mas `count` peças dela ainda não passaram.
    case missing(Checkpoint, count: Int)
    /// A parte está completa; `next` é a seguinte, se houver.
    case partFinished(PiecePart, next: PiecePart?)
}

/// Um botão que o curso põe numa tela comum: rótulo, símbolo, dica e o que faz.
package struct PieceAction {
    package var title: String
    /// No menu, onde os itens vão em maiúsculas de título ("View in Network").
    package var menuTitle: String
    package var symbol: String
    package var help: String?
    package var perform: @MainActor () -> Void

    package init(title: String, menuTitle: String? = nil, symbol: String, help: String? = nil, perform: @escaping @MainActor () -> Void) {
        self.title = title
        self.menuTitle = menuTitle ?? title
        self.symbol = symbol
        self.help = help
        self.perform = perform
    }
}

/// O desenho que um curso põe acima dos passos de um teste. O painel o põe ao lado dos passos
/// quando sobra largura, em cima quando sobra altura, e senão rolando junto com eles.
package struct StepPicture {
    /// A largura que ele precisa para não rolar de lado.
    package var natural: CGFloat
    /// A largura que ele usa quando o painel é largo.
    package var wide: CGFloat
    package var draw: (CGFloat) -> AnyView

    package init(natural: CGFloat, wide: CGFloat, draw: @escaping (CGFloat) -> AnyView) {
        self.natural = natural
        self.wide = wide
        self.draw = draw
    }
}

extension PieceCourse {
    package func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    package func practice(for reading: Reading) -> PieceAction? { part(of: reading)?.lab }

    package var allCheckpoints: [Checkpoint] { parts.flatMap(\.book.checkpoints) }

    /// A parte de um checkpoint: os vizinhos dele, o "n de N" e o fim da parte.
    package func part(of checkpoint: Checkpoint) -> PiecePart? {
        parts.first { $0.book.checkpoint(id: checkpoint.id) != nil }
    }

    package func part(of reading: Reading) -> PiecePart? {
        parts.first { $0.readings.contains(reading) }
    }

    /// Os checkpoints da parte de um checkpoint, em ordem.
    package func book(of checkpoint: Checkpoint) -> CheckpointBook {
        part(of: checkpoint)?.book ?? CheckpointBook(checkpoints: [checkpoint])
    }

    /// Leituras e peças na ordem da barra lateral, também de uma parte para a outra.
    package var path: [CourseStep] {
        parts.flatMap { part in
            part.readings.map { CourseStep(key: Reading.route($0.id), title: $0.title) }
                + part.book.checkpoints.map { CourseStep(key: Checkpoint.route($0.id), title: $0.title) }
        }
    }

    package func open(step key: String) {
        let id = String(key.drop { $0 != ":" }.dropFirst())
        if key == Reading.route(id) { openReading(id) } else { openCheckpoint(id) }
    }

    /// O menu do checkpoint ou da leitura na tela; nas outras telas, nenhum.
    package var screenMenu: MenuContent? {
        if let checkpoint = currentCheckpoint { return session(checkpoint).menu }
        guard let reading = currentReading else { return nil }
        return CourseSteps.chapterMenu(CourseSteps(path, at: Reading.route(reading.id)), language) { self.open(step: $0) }
    }

    /// O que fazer depois de resolver um checkpoint. A última peça da parte só a fecha quando as
    /// outras também passaram; antes disso, o passo é a primeira que falta.
    package func nextStep(after checkpoint: Checkpoint) -> PieceNextStep? {
        guard let index = parts.firstIndex(where: { $0.book.checkpoint(id: checkpoint.id) != nil }) else { return nil }
        let part = parts[index]
        if let next = part.book.next(after: checkpoint.id) { return .piece(next) }
        let missing = part.book.checkpoints.filter { $0.id != checkpoint.id && !progress.progress($0.id).solved }
        if let first = missing.first { return .missing(first, count: missing.count) }
        return .partFinished(part, next: parts.dropFirst(index + 1).first { !$0.isOptional })
    }

    /// Os capítulos da parte de um capítulo.
    package func chapters(with reading: Reading) -> [Reading] {
        part(of: reading)?.readings ?? [reading]
    }

    /// As peças do aluno no laboratório: a última versão de cada uma que passou em todos os testes.
    package var minePieces: [MinePiece] { progress.minePieces(allCheckpoints) }

    /// `-test solution` no laboratório: as soluções de todos os checkpoints como peças do aluno,
    /// resolvidas e em uso.
    package func installSolutions() {
        for checkpoint in allCheckpoints {
            progress.update(checkpoint.id) {
                $0.code = checkpoint.solution
                $0.solved = true
                $0.passingCode = checkpoint.solution
            }
        }
    }

    /// Roda uma vez os testes das peças resolvidas num progresso de antes de `passingCode`: a que
    /// passa agora entra no laboratório com o código de agora; a que não passa fica com a
    /// referência até passar de novo. Devolve se alguma entrou.
    @discardableResult
    package func confirmSolvedPieces() async -> Bool {
        let language = language
        var changed = false
        for checkpoint in allCheckpoints {
            let saved = progress.progress(checkpoint.id)
            guard saved.needsPassingCheck, let code = saved.code else { continue }
            guard case .ran(let runs) = await pieces.test(checkpoint, code: code, language: language),
                  !runs.isEmpty, runs.allSatisfy(\.passed) else { continue }
            // Outro idioma (outro arquivo) ou outro código enquanto os testes rodavam: o que passou
            // já não é o que está gravado.
            guard language == self.language else { return changed }
            progress.update(checkpoint.id) {
                guard $0.needsPassingCheck, $0.code == code else { return }
                $0.passingCode = code
                changed = true
            }
        }
        return changed
    }
}
