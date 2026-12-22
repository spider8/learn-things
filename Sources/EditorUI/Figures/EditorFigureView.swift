import EditorCore
import PieceUI
import SwiftUI

struct EditorFigureView: View {
    static let all = PieceFigures(course: .editor) { id in
        EditorFigure(rawValue: id).map { AnyView(EditorFigureView(figure: $0)) }
    }

    let figure: EditorFigure

    var body: some View {
        switch figure {
        case .bytes: BytesFigure()
        case .openText: OpenTextFigure()
        case .bufferContract: BufferContractFigure()
        case .lineArray: LineArrayFigure()
        case .gapBuffer: GapBufferFigure()
        case .pieceTable: PieceTableFigure()
        case .lineIndex: LineIndexFigure()
        case .costs: CostsFigure()
        case .editorLoop: EditorLoopFigure()
        case .editorState: EditorStateFigure()
        case .kiloLoop: KiloLoopFigure()
        case .cursorModes: CursorModesFigure()
        case .commandSentence: CommandSentenceFigure()
        case .verbNoun: VerbNounFigure()
        case .commandPipeline: CommandPipelineFigure()
        case .rangeKinds: RangeKindsFigure()
        case .rangeExceptions: RangeExceptionsFigure()
        case .registerPut: RegisterPutFigure()
        case .cursorLanding: CursorLandingFigure()
        case .changeRecorder: ChangeRecorderFigure()
        case .undoDot: UndoDotFigure()
        case .commandGrammar: CommandGrammarFigure()
        case .commandWords: CommandWordsFigure()
        }
    }
}
