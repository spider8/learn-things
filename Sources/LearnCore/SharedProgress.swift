import Foundation

/// O que vale nos dois idiomas de um curso: o que foi resolvido, com quanta ajuda, e os capítulos
/// lidos. O código fica de fora, porque é escrito sobre o arquivo inicial de um idioma, com os
/// nomes dele.
public struct SharedProgress: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public var solved: Bool
        public var hintsShown: Int
        public var sawSolution: Bool
        /// Nas previsões, o `id` da opção respondida, o mesmo nos dois idiomas.
        public var prediction: String?

        public init(solved: Bool = false, hintsShown: Int = 0, sawSolution: Bool = false, prediction: String? = nil) {
            self.solved = solved
            self.hintsShown = hintsShown
            self.sawSolution = sawSolution
            self.prediction = prediction
        }

        func union(_ other: Item) -> Item {
            // Com respostas diferentes, vale a que acertou.
            let theirs = other.solved && !solved
            return Item(solved: solved || other.solved,
                        hintsShown: max(hintsShown, other.hintsShown),
                        sawSolution: sawSolution || other.sawSolution,
                        prediction: theirs ? other.prediction ?? prediction : prediction ?? other.prediction)
        }
    }

    public var items: [String: Item]
    public var read: Set<String>

    /// Um item em que nada aconteceu fica de fora, como se não houvesse entrada para ele.
    public init(items: [String: Item], read: Set<String>) {
        self.items = items.filter { $0.value != Item() }
        self.read = read
    }

    func union(_ other: SharedProgress) -> SharedProgress {
        SharedProgress(items: items.merging(other.items) { $0.union($1) }, read: read.union(other.read))
    }
}

/// O progresso de um curso que tem um arquivo por idioma.
public protocol BilingualProgress: Codable {
    /// Se há código do aluno para o item neste idioma.
    func hasCode(_ id: String) -> Bool
    /// Atribuir troca essa parte inteira: um item que não está no valor novo volta a não resolvido,
    /// e o código dele fica.
    var shared: SharedProgress { get set }
}

/// O arquivo de progresso de um curso num idioma, em dia com o do outro. Ao abrir, junta o que os
/// dois têm em `SharedProgress`; ao gravar, repete essa parte no outro.
@MainActor
public final class BilingualProgressFile<State: BilingualProgress> {
    private let file: ProgressFile<State>

    public init(url: URL, course: CourseID? = nil) {
        file = ProgressFile(url: url, course: course)
        file.didWrite = { [weak self] in self?.share($0) }
    }

    public var url: URL { file.url }

    /// O que está gravado, ou `new` se ainda não há arquivo neste idioma.
    public func load(orElse new: State) -> State {
        var state = file.load() ?? new
        if let twin { state.shared = state.shared.union(twin.state.shared) }
        return state
    }

    /// O arquivo do outro idioma, se já existe. Lê do disco, como `hasCodeInOtherLanguage`.
    public var inOtherLanguage: State? { twin?.state }

    /// O aluno escreveu este item no outro idioma. Lê o arquivo de lá: pergunte uma vez por tela.
    public func hasCodeInOtherLanguage(_ id: String) -> Bool { twin?.state.hasCode(id) ?? false }

    public func save(_ state: State) { file.save(state) }
    public func flush() { file.flush() }
    public func move(to next: URL) { file.move(to: next) }

    private var twin: (url: URL, state: State)? {
        guard let url = ProgressFile<State>.twin(of: file.url), let data = try? Data(contentsOf: url),
              let state = try? JSONDecoder().decode(State.self, from: data) else { return nil }
        return (url, state)
    }

    /// Sem arquivo no outro idioma não há o que atualizar: `load` junta quando ele for criado.
    private func share(_ state: State) {
        guard var twin, twin.state.shared != state.shared else { return }
        twin.state.shared = state.shared
        if let data = try? JSONEncoder().encode(twin.state) {
            try? data.write(to: twin.url, options: .atomic)
        }
    }
}
