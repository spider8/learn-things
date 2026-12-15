import Foundation

/// Um item de um curso como o diário o mostra fora do curso: o título, onde fica e como ele volta
/// na revisão. Cada curso entrega os seus (`CourseEntry.items`), fora da thread principal.
public struct StudyItem: Sendable, Equatable, Identifiable {
    public enum Review: Sendable, Hashable {
        /// Responde-se na própria tela de revisão: as perguntas do SQL e as previsões.
        case inline
        /// Refaz-se no curso, a partir do código inicial.
        case redo
        /// Não volta: os checkpoints do TCP (levam horas) e os exercícios sem corretor.
        case never
    }

    public let id: String
    public let title: String
    /// O capítulo ou a parte em que o item fica, já no idioma; `nil` onde não há um.
    public let place: String?
    public let review: Review

    public init(id: String, title: String, place: String? = nil, review: Review) {
        self.id = id
        self.title = title
        self.place = place
        self.review = review
    }
}

/// Uma tela de um curso que dá para abrir: capítulo, leitura, exercício, checkpoint ou
/// ferramenta. O histórico e as anotações guardam só a rota e buscam aqui o título no idioma.
public struct CoursePlace: Sendable, Equatable {
    /// Como em `-route`: "chapter:c20", "exercise:variaveis1", "welcome".
    public let route: String
    public let title: String
    /// A parte do curso em que a tela fica, já no idioma; `nil` onde o título basta.
    public let place: String?

    public init(route: String, title: String, place: String? = nil) {
        self.route = route
        self.title = title
        self.place = place
    }
}

/// Um ponto fraco: um item do catálogo de um curso com o que o diário sabe dele.
public struct WeakSpot: Sendable, Equatable, Identifiable {
    public let course: CourseID
    public let item: StudyItem
    public let entry: StudyEntry

    public init(course: CourseID, item: StudyItem, entry: StudyEntry) {
        self.course = course
        self.item = item
        self.entry = entry
    }

    public var id: String { StudyLog.key(course, item.id) }

    /// Por que o item é fraco, já no idioma.
    public func reason(_ language: AppLanguage) -> String {
        if entry.missed > 0 {
            return entry.missed == 1
                ? language.t("answered wrong", "respondeu errado")
                : language.t("answered wrong \(entry.missed) times", "respondeu errado \(entry.missed) vezes")
        }
        return entry.help == .solution
            ? language.t("saw the solution", "viu a solução")
            : language.t("used hints", "usou dicas")
    }

    /// Os pontos fracos dos cursos, na ordem dos cursos e de cada catálogo: primeiro os que viram
    /// a solução ou erraram, depois os que só usaram dicas. Só entram os itens que voltam na
    /// revisão: um item sai da lista ao ser acertado nela, e um checkpoint do TCP ficaria para sempre.
    public static func list(entries: [String: StudyEntry], catalogs: [(CourseID, [StudyItem])]) -> [WeakSpot] {
        let all = catalogs.flatMap { course, items in
            items.compactMap { item -> WeakSpot? in
                guard item.review != .never,
                      let entry = entries[StudyLog.key(course, item.id)], entry.isWeak else { return nil }
                return WeakSpot(course: course, item: item, entry: entry)
            }
        }
        let strong = all.filter { $0.entry.missed > 0 || $0.entry.help == .solution }
        let mild = all.filter { !($0.entry.missed > 0 || $0.entry.help == .solution) }
        return strong + mild
    }
}
