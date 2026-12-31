import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Saving the profile and reading it back 3 s later, through replicas with different lags.
struct ReadYourWritesFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var choice = ReplicaChoice(.b, .none)

    var body: some View {
        let story = story
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Technique", "Técnica"), selection: $choice.technique, options: [
                    (.none, lang.t("none", "nenhuma")), (.twoSeconds, lang.t("primary for 2 s", "primário por 2 s")), (.fiveSeconds, lang.t("primary for 5 s", "primário por 5 s")),
                    (.sticky, lang.t("always the same replica", "sempre a mesma réplica")), (.token, lang.t("LSN token", "token de LSN")),
                ])
                FigurePicker(label: lang.t("Replica", "Réplica"), selection: $choice.replica, options: ReplicaChoice.Replica.allCases.map { ($0, "\($0.rawValue): \(delay($0))") })
            }
            LanePlayer(lanes: [lang.t("user", "usuário"), "app", lang.t("primary", "primário"), lang.t("replica", "réplica")],
                       events: story.map(\.0), notes: story.map(\.1))
                .id(choice)
        }
    }

    private func delay(_ replica: ReplicaChoice.Replica) -> String {
        let seconds = (Double(replica.millisecondsBehind) / 1000).formatted(.number.locale(Locale(identifier: lang.t("en_US", "pt_BR"))))
        return lang.t("\(seconds) s behind", "\(seconds) s atrás")
    }

    private var story: [(LaneEvent, String)] {
        let replica = choice.replica, good = choice.seesWrite, primary = choice.readsPrimary
        var events: [(LaneEvent, String)] = [
            (.message(1, from: 0, to: 1, lang.t("saves the profile", "salva o perfil")), lang.t("The user changes their name and saves.", "O usuário muda o nome e salva.")),
            (.message(2, from: 1, to: 2, "UPDATE; COMMIT", detail: choice.technique == .token ? "LSN \(ReplicaChoice.token)" : nil),
             choice.technique == .token ? lang.t("After the `COMMIT`, the application reads the LSN of the primary and keeps it in the user's session.", "Depois do `COMMIT`, a aplicação lê o LSN do primário e o guarda na sessão do usuário.")
                 : lang.t("Every write goes to the primary. The replicas will receive it a little later.", "Toda escrita vai ao primário. As réplicas vão recebê-la um pouco depois.")),
            (.message(3, from: 0, to: 1, lang.t("opens the profile", "abre o perfil"), detail: lang.t("3 s later", "3 s depois")), lang.t("Three seconds later, the next page reads the profile.", "Três segundos depois, a página seguinte lê o perfil.")),
        ]
        if choice.technique == .token {
            events.append((.message(4, from: 1, to: 3, lang.t("reached the token?", "já passou do token?"), detail: replica.replayed, tint: good && !primary ? Theme.pass : Theme.warn),
                           primary ? lang.t("The replica is at `\(replica.replayed)`, before the token `\(ReplicaChoice.token)`. The application waits a little, asks again and gives up on it.",
                                            "A réplica está em `\(replica.replayed)`, antes do token `\(ReplicaChoice.token)`. A aplicação espera um pouco, pergunta de novo e desiste dela.")
                               : lang.t("The replica is at `\(replica.replayed)`, at or past the token `\(ReplicaChoice.token)`. It has the write.",
                                        "A réplica está em `\(replica.replayed)`, no token `\(ReplicaChoice.token)` ou adiante dele. Ela tem a escrita.")))
        }
        events.append((.message(5, from: 1, to: primary ? 2 : 3, "SELECT"), route))
        events.append((.message(6, from: primary ? 2 : 3, to: 0, good ? lang.t("new name", "nome novo") : lang.t("old name", "nome antigo"), tint: good ? Theme.pass : Theme.fail), ending))
        return events
    }

    private var route: String {
        switch choice.technique {
        case .none: lang.t("Reads go to a replica, whatever it has replayed.", "A leitura vai a uma réplica, tenha ela reaplicado o que for.")
        case .twoSeconds: lang.t("The 2 s have passed, and the application trusts the replica again.", "Os 2 s passaram, e a aplicação volta a confiar na réplica.")
        case .fiveSeconds: lang.t("It's still within the 5 s, and the read goes to the primary, even if the replica could have served it.", "Ainda está dentro dos 5 s, e a leitura vai ao primário, mesmo que a réplica pudesse servir.")
        case .sticky: lang.t("This session always reads from the same replica. That way time never goes backwards for it, but the replica may be behind.", "Esta sessão lê sempre da mesma réplica. Assim o tempo não anda para trás para ela, mas a réplica pode estar atrasada.")
        case .token: choice.readsPrimary ? lang.t("The read goes to the primary, only because this replica can't serve it.", "A leitura vai ao primário, e só porque esta réplica não serve.") : lang.t("The read goes to the replica, and the primary is spared.", "A leitura vai à réplica, e o primário é poupado.")
        }
    }

    private var ending: String {
        if !choice.seesWrite {
            return choice.technique == .twoSeconds
                ? lang.t("The replica was \(delay(choice.replica)), more than the 2 s of the rule. The user thinks the change **wasn't saved**.", "A réplica estava \(delay(choice.replica)), mais que os 2 s da regra. O usuário acha que a mudança **não foi salva**.")
                : lang.t("The replica hasn't replayed the write yet. The user thinks the change **wasn't saved**.", "A réplica ainda não reaplicou a escrita. O usuário acha que a mudança **não foi salva**.")
        }
        switch choice.technique {
        case .none, .sticky, .twoSeconds: return lang.t("It worked because this replica was up to date. Try `replica-b`.", "Deu certo porque esta réplica estava em dia. Experimente a `replica-b`.")
        case .fiveSeconds: return lang.t("It worked, at the primary's expense. If a replica falls more than 5 s behind, the defect comes back.", "Deu certo, à custa do primário. Se uma réplica atrasar mais de 5 s, o defeito volta.")
        case .token: return lang.t("The token asks whether the replica has **this** write, and that's why it works with any delay.", "O token pergunta se a réplica tem **esta** escrita, e por isso funciona com qualquer atraso.")
        }
    }
}
