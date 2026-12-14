import Testing
import LearnCore

struct MemoryDiagramTests {
    @Test func parsesFramesAndHeap() throws {
        let diagram = try MemoryDiagram("main\n  s: -> a  len 2\nheap\n  a: [o i]")
        let step = try #require(diagram.steps.first)
        #expect(step.frames.map(\.name) == ["main"])
        #expect(step.heap.first?.cells == ["o", "i"])
    }

    @Test func errorsComeInTheAppLanguage() {
        let en = #expect(throws: MemoryDiagram.ParseError.self) { try MemoryDiagram("main\n  s 1", language: .en) }
        #expect(en?.description == "line 2: expected `name: value`")
        let pt = #expect(throws: MemoryDiagram.ParseError.self) { try MemoryDiagram("main\n  s 1", language: .pt) }
        #expect(pt?.description == "linha 2: esperava `nome: valor`")
    }

    @Test func aMissingTargetNamesTheStepWithoutALine() {
        let error = #expect(throws: MemoryDiagram.ParseError.self) { try MemoryDiagram("--- antes\nmain\n  s: -> b", language: .pt) }
        #expect(error?.description == "main.s aponta para b, que não existe no passo antes")
    }
}
