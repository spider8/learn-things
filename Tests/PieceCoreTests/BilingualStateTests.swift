import LearnCore
import PieceCore
import Testing

/// Zerar num idioma tira o resolvido do outro, sem tocar no código nem no que o curso guarda.
@Test func clearingWhatIsSharedKeepsTheCode() {
    var state = PieceState(extras: ["text": .string("meu")])
    state.checkpoints["a"] = CheckpointProgress()
    state.checkpoints["a"]?.code = "x"
    state.checkpoints["a"]?.record(run: "x", passed: 3, total: 3, allPassed: true)
    state.shared = SharedProgress(items: ["b": .init(solved: true)], read: ["intro"])
    #expect(state.checkpoints["a"]?.solved == false)
    #expect(state.checkpoints["a"]?.total == 0)
    #expect(state.checkpoints["a"]?.code == "x")
    #expect(state.checkpoints["b"]?.solved == true)
    #expect(state.readings == ["intro"] && state.extras["text"] == .string("meu"))
}
