/// Os números das telas e das figuras: um jeito só de escrever uma quantidade nos dez cursos.
public extension AppLanguage {
    /// Um número com o separador de milhar do idioma: "1,500" e "1.500".
    func number(_ n: Int) -> String { n.formatted(.number.locale(locale)) }

    /// A quantidade com o nome no número certo: "1 linha", "1.500 linhas".
    func many(_ n: Int, _ en: String, _ enMany: String, _ pt: String, _ ptMany: String) -> String {
        number(n) + " " + noun(n, en, enMany, pt, ptMany)
    }

    /// Só o nome (ou o verbo, ou o artigo), para quando o número está noutro lugar da frase.
    func noun(_ n: Int, _ en: String, _ enMany: String, _ pt: String, _ ptMany: String) -> String {
        n == 1 ? t(en, pt) : t(enMany, ptMany)
    }
}
