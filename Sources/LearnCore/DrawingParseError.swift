/// O que impede a leitura de um desenho escrito à mão num capítulo (`memoria`, `cola`, `pastas`,
/// `alinhamento`). A mensagem sai no idioma do app: quem lê é o autor do capítulo.
public struct DrawingParseError: Error, Sendable, CustomStringConvertible {
    /// A linha do bloco, contando de 1; 0 quando o erro é do desenho inteiro.
    public let line: Int
    public let message: String
    let language: AppLanguage

    public var description: String {
        line == 0 ? message : language.t("line \(line): ", "linha \(line): ") + message
    }
}
