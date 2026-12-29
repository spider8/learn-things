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
        let en = #expect(throws: DrawingParseError.self) { try MemoryDiagram("main\n  s 1", language: .en) }
        #expect(en?.description == "line 2: expected `name: value`")
        let pt = #expect(throws: DrawingParseError.self) { try MemoryDiagram("main\n  s 1", language: .pt) }
        #expect(pt?.description == "linha 2: esperava `nome: valor`")
    }

    @Test func aMissingTargetNamesTheStepWithoutALine() {
        let error = #expect(throws: DrawingParseError.self) { try MemoryDiagram("--- antes\nmain\n  s: -> b", language: .pt) }
        #expect(error?.description == "main.s aponta para b, que não existe no passo antes")
    }

    @Test func aBlockNobodyPointsToWaitsForTheCollector() throws {
        for mark in ["sem dono", "unowned"] {
            let block = try #require(MemoryDiagram("main\n  n: 1\nheap\n  a: \(mark) [o i]").steps.first?.heap.first)
            #expect(block.orphan && !block.freed && block.cells == ["o", "i"])
        }
    }
}
