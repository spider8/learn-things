import LearnCore
import LearnUI
import SwiftUI

/// O Rascunho de um curso. O do Go e o do Shell são o mesmo, de um arquivo só
/// (`SingleFilePlayground`); o do Rust tem vários arquivos e Cargo, e fica no RustUI.
@MainActor
package protocol CoursePlayground: AnyObject {
    var app: CourseModel? { get set }
    /// Um exemplo como veio, ou nada: trocar o código não perde trabalho do aluno.
    var holdsOnlyAnExample: Bool { get }
    /// Troca o código do Rascunho (por um exemplo de capítulo) e abre a tela.
    func open(_ source: String)
    /// Depois da troca de idioma: o que estava salvo no arquivo do outro idioma, ou, sem nada lá, o que o
    /// aluno escreveu aqui. Um exemplo dá lugar ao inicial do outro idioma.
    func reload(language: AppLanguage)
    func reset()
    /// `-test` com a tela do Rascunho aberta: põe o código no editor, se veio um, e executa.
    func runAtLaunch(_ code: String?)
    /// O menu Rascunho, enquanto a tela está aberta.
    var menu: MenuContent { get }
    var screen: AnyView { get }
    var inspector: AnyView { get }
}
