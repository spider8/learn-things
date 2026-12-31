import LearnCore
import LearnUI
import SwiftUI

/// A search that arrives at the leaf in the middle of a split, with and without the *high key*. The
/// leaf is the one that splits in the split figure.
struct SplitWhileSearchingFigure: View {
    enum Way: CaseIterable { case link, none, lock }

    @Environment(\.appLanguage) private var lang
    @State private var way = Way.link

    var body: some View {
        let story = story
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("What protects the search", "O que protege a busca"), selection: $way, options: [
                (.link, lang.t("high key and link", "high key e link")), (.none, lang.t("nothing", "nada")), (.lock, lang.t("lock the path", "travar o caminho")),
            ])
            LanePlayer(lanes: [lang.t("searches", "procura"), lang.t("pages", "páginas"), lang.t("inserts", "insere")], events: story.map(\.0), notes: story.map(\.1)).id(way)
        }
    }

    private var story: [(LaneEvent, String)] {
        let parent: (LaneEvent, String) = (.message(1, from: 0, to: 1, "600?", detail: lang.t("parent: block 1", "pai: bloco 1")),
            lang.t("The search for 600 reads the parent. The next separator is 734, so 600 is in **block 1**.", "A busca por 600 lê o pai. O separador seguinte é 734, então 600 está no **bloco 1**."))
        let split: LaneEvent = .message(2, from: 2, to: 1, lang.t("splits block 1", "divide o bloco 1"), detail: "326…732 → 8", tint: Theme.warn)
        if way == .lock {
            return [
                (.message(1, from: 0, to: 1, "600?", detail: lang.t("locks root and leaf", "trava raiz e folha")),
                 lang.t("Without the high key, the search has to lock everything on its way down, so that nothing changes under it.", "Sem a high key, a busca teria de travar tudo o que atravessa, para nada mudar embaixo dela.")),
                (.note(2, at: 2, lang.t("waits", "espera"), tint: Theme.fail),
                 lang.t("Whoever inserts waits. The root is on **everyone's** path, and one lock there stops the whole index.", "Quem insere espera. A raiz está no caminho de **todo mundo**, e uma trava ali para o índice inteiro.")),
                (.message(3, from: 1, to: 0, lang.t("finds 600", "acha o 600"), tint: Theme.pass),
                 lang.t("The answer is right, and it cost the concurrency.", "A resposta está certa, e custou a concorrência.")),
            ]
        }
        let moved = lang.t("Before it gets there, an insert splits the leaf. Keys 326 to 732 move to **block 8**, and the parent doesn't know it yet.",
                           "Antes de ela chegar, uma inserção divide a folha. As chaves de 326 a 732 vão para o **bloco 8**, e o pai ainda não sabe.")
        if way == .none {
            return [parent, (split, moved),
                    (.message(3, from: 1, to: 0, lang.t("not here", "não está aqui"), detail: lang.t("block 1", "bloco 1"), tint: Theme.fail),
                     lang.t("In block 1 the last key is 324. The search answers that 600 **doesn't exist**, with the row in the table.", "No bloco 1 a última chave é 324. A busca responde que o 600 **não existe**, com a linha na tabela."))]
        }
        return [parent, (split, moved),
            (.message(3, from: 1, to: 0, "high key = 326", detail: lang.t("block 1", "bloco 1"), tint: Theme.warn),
             lang.t("In block 1, the high key says that only keys below 326 live here. Since 600 is past it, the page **was split**.", "No bloco 1, a high key diz que ali só moram chaves menores que 326. Como 600 passa dela, a página **foi dividida**.")),
            (.message(4, from: 0, to: 1, lang.t("one to the right", "uma à direita"), detail: lang.t("block 8", "bloco 8")),
             lang.t("The search follows the link to the right sibling, without going back to the root.", "A busca segue o link para a irmã da direita, sem voltar à raiz.")),
            (.message(5, from: 1, to: 0, lang.t("finds 600", "acha o 600"), tint: Theme.pass),
             lang.t("It's in block 8. The search never waited for the insert.", "Está no bloco 8. A busca não esperou a inserção em nenhum momento.")),
            (.message(6, from: 2, to: 1, lang.t("tells the parent", "avisa o pai"), detail: "326 → 8", tint: Theme.warn),
             lang.t("Only now does the parent learn about block 8. It could be this late because the tree was already right.", "Só agora o pai fica sabendo do bloco 8. Podia atrasar assim porque a árvore já estava certa."))]
    }
}
