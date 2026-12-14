import LearnCore

/// Até quantos caracteres um diagrama do guia aceita no campo de entrada. Os exemplos do guia
/// têm de 5 a 21; os limites deixam espaço para brincar e impedem que uma colagem grande
/// trave o curso montando milhares de passos, cada um com a pilha e as árvores inteiras.
public struct InputLimit: Sendable, Hashable {
    public let maxLength: Int

    public init(maxLength: Int) {
        self.maxLength = maxLength
    }

    /// Os passo a passo (descida recursiva, LL(1), LR e o laço do Pratt): cada passo guarda a
    /// pilha e as árvores do momento.
    public static let stepByStep = InputLimit(maxLength: 60)
    /// O laboratório de precedência monta uma árvore só.
    public static let prattLab = InputLimit(maxLength: 100)

    public func admits(_ source: String) -> Bool { source.count <= maxLength }

    /// A mensagem para uma entrada que passou do limite; nil quando ela cabe.
    public func violation(_ source: String, language: AppLanguage) -> String? {
        guard !admits(source) else { return nil }
        return language.t(
            "The input has \(source.count) characters; this diagram takes up to \(maxLength). Shorten it to see the parse.",
            "A entrada tem \(source.count) caracteres; este diagrama aceita até \(maxLength). Encurte-a para ver a análise."
        )
    }

    /// Roda `body` com a entrada se ela cabe; senão nem chama, e a falha traz a mensagem.
    public func run<T>(_ source: String, language: AppLanguage, _ body: (String) throws -> T) -> Result<T, GuideEngineError> {
        if let violation = violation(source, language: language) {
            return .failure(GuideEngineError(message: violation))
        }
        do {
            return .success(try body(source))
        } catch let error as GuideEngineError {
            return .failure(error)
        } catch {
            return .failure(GuideEngineError(message: "\(error)"))
        }
    }
}
