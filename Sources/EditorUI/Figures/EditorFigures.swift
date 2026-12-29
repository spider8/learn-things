import EditorCore
import LearnUI
import PieceUI
import SwiftUI

enum EditorFigures {
    static let all = CourseFigures(course: .editor, groups: [
        EditorFigure.self,
        SequenceFigure.self,
        StorageFigure.self,
        TreeFigure.self,
        LoopFigure.self,
        ModeFigure.self,
        ScreenFigure.self,
        CommandFigure.self,
    ])
}

extension EditorFigure: FigureGroup {
    public var body: some View {
        switch self {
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
