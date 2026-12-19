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
    /// A seção da leitura aberta para onde rolar: do índice do painel, do `-anchor` ou da busca.
    var readingJump: String? { get set }

    func openCheckpoint(_ id: String)
    func openReading(_ id: String)

    /// Uma ação a mais na barra e no menu do checkpoint, depois de "Mostrar a solução".
    func extraAction(for checkpoint: Checkpoint) -> PieceAction?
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
    /// "Experimente no laboratório", no painel das leituras da parte.
    package var lab: PieceAction?

    package init(book: CheckpointBook, readings: [Reading], readingsTitle: String, readingsEnd: String, startLabel: String,
                 finished: String, lab: PieceAction?) {
        self.book = book
        self.readings = readings
        self.readingsTitle = readingsTitle
        self.readingsEnd = readingsEnd
        self.startLabel = startLabel
        self.finished = finished
        self.lab = lab
    }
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

    /// Os capítulos da parte de um capítulo.
    package func chapters(with reading: Reading) -> [Reading] {
        part(of: reading)?.readings ?? [reading]
    }
}
