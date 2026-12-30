import CryptoKit
import Foundation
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
    /// Depois da troca de idioma, com o progresso já no arquivo do outro. O que o aluno escreveu vai junto
    /// (`carriesWork`) enquanto ele não tiver mexido no Rascunho de lá (`DraftCarrier`); senão, vale o de lá. Um
    /// exemplo não vai: o outro idioma tem os seus.
    func reload(language: AppLanguage, carriesWork: Bool)
    func reset()
    /// `-test` com a tela do Rascunho aberta: põe o código no editor, se veio um, e executa.
    func runAtLaunch(_ code: String?)
    /// O menu Rascunho, enquanto a tela está aberta.
    var menu: MenuContent { get }
    var screen: AnyView { get }
    var inspector: AnyView { get }
    /// O que a tela põe na barra, para o caminho.
    var toolbarButtons: [ScreenButton] { get }
}

/// Decide de quem é o Rascunho numa troca de idioma. Cada idioma guarda o seu, e o que não foi mexido desde a última
/// troca é uma cópia velha do outro: um idioma só fica com código próprio quando o aluno escreveu nos dois.
@MainActor
package struct DraftCarrier {
    /// O resumo do que os dois idiomas tinham na última troca em que o código foi junto.
    private(set) var carried: String?

    package init(_ progress: ProgressStore) { carried = progress.playgroundCarried }

    /// `saved` é o que o outro idioma guarda, ou `nil`; `isExample`, se aquilo é só um exemplo. Um exemplo que o aluno
    /// pôs lá no lugar do próprio código fica.
    package func replaces(_ saved: String?, isExample: Bool, in progress: ProgressStore) -> Bool {
        guard let saved else { return true }
        return isExample && !progress.playgroundChosen || Self.digest(saved) == carried
    }

    /// O aluno confirmou que o código dele, neste idioma, dá lugar a outro. A cópia que ficou no outro idioma passa a
    /// ser a única, e nada do que vier daqui a cobre.
    package mutating func gaveUp(in progress: ProgressStore) {
        carried = nil
        progress.playgroundCarried = nil
        progress.playgroundChosen = true
    }

    /// Os dois idiomas ficaram com o mesmo Rascunho.
    package mutating func matched(_ draft: String, in progress: ProgressStore) {
        carried = Self.digest(draft)
        progress.playgroundCarried = carried
        progress.playgroundChosen = false
    }

    /// Cada idioma ficou com o seu: vale o que o de agora já tinha gravado.
    package mutating func kept(in progress: ProgressStore) { carried = progress.playgroundCarried }

    private static func digest(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
