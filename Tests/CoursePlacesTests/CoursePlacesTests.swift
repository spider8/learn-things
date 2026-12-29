import LearnCore
import LearnUI
import Testing
@testable import ProjectionUI
@testable import BrowserUI
@testable import CodeUI
@testable import DatabaseUI
@testable import EditorUI
@testable import GoUI
@testable import ParsersUI
@testable import RustUI
@testable import SQLUI
@testable import ShellUI
@testable import TCPUI

/// O catálogo de telas de cada curso: o histórico e as anotações guardam só a rota e abrem a tela
/// por ela, então toda rota do catálogo precisa abrir no curso, nos dois idiomas.
struct CoursePlacesTests {
    static let courses: [(entry: CourseEntry, opens: @Sendable (String) -> Bool)] = [
        (TCPCourse.entry, { TCPUI.Route(key: $0) != nil }),
        (SQLCourse.entry, { SQLUI.Route(key: $0) != nil }),
        (ParsersCourse.entry, { ParsersUI.Route(key: $0) != nil }),
        (RustCourse.entry, { CodeUI.Route(key: $0) != nil }),
        (GoCourse.entry, { CodeUI.Route(key: $0) != nil }),
        (ShellCourse.entry, { CodeUI.Route(key: $0) != nil }),
        (DatabaseCourse.entry, { DatabaseUI.Route(key: $0) != nil }),
        (EditorCourse.entry, { EditorUI.Route(key: $0) != nil }),
        (ProjectionCourse.entry, { ProjectionUI.Route(key: $0) != nil }),
        (BrowserCourse.entry, { BrowserUI.Route(key: $0) != nil }),
    ]

    @Test(arguments: 0..<courses.count)
    func everyPlaceOpensInBothLanguages(_ index: Int) {
        let (entry, opens) = Self.courses[index]
        let english = entry.places(.en)
        let portuguese = entry.places(.pt)
        // Um curso que não carregou fica só com a Visão geral; um que está nascendo, como o
        // Navegador na fase 1, já tem leitura e peça.
        #expect(english.count > 2, "\(entry.id): \(english.count) places")
        #expect(english.map(\.route) == portuguese.map(\.route), "\(entry.id): the languages list different screens")
        #expect(Set(english.map(\.route)).count == english.count, "\(entry.id): repeated routes")
        for place in english + portuguese {
            #expect(opens(place.route), "\(entry.id): \(place.route) does not open")
            #expect(!place.title.isEmpty, "\(entry.id): \(place.route) has no title")
        }
        #expect(english.contains { $0.route.hasPrefix("chapter:") || $0.route.hasPrefix("reading:") })
    }

    /// Os marcadores de seção ficam num arquivo só para os dois idiomas: cada tela tem as mesmas
    /// âncoras em inglês e em português, sem repetir, e todo capítulo ou leitura tem seções.
    @Test(arguments: 0..<courses.count)
    func sectionsKeepTheirAnchorsAcrossLanguages(_ index: Int) {
        let entry = Self.courses[index].entry
        let english = entry.places(.en)
        let portuguese = entry.places(.pt)
        for (en, pt) in zip(english, portuguese) {
            #expect(en.sections.map(\.id) == pt.sections.map(\.id), "\(entry.id): \(en.route)")
            #expect(Set(en.sections.map(\.id)).count == en.sections.count, "\(entry.id): \(en.route) repeats an anchor")
            for section in en.sections + pt.sections {
                #expect(!section.title.isEmpty && !section.jump.isEmpty, "\(entry.id): \(en.route)#\(section.id)")
            }
        }
        let pages = english.filter { $0.route.hasPrefix("chapter:") || $0.route.hasPrefix("reading:") }
        // Os capítulos curtos do Parsers não têm seções: um terço deles.
        #expect(pages.filter(\.sections.isEmpty).count <= pages.count / 2, "\(entry.id): pages without sections")
        let items = english.filter { $0.route.hasPrefix("exercise:") || $0.route.hasPrefix("checkpoint:") }
        #expect(items.filter { !$0.sections.isEmpty }.isEmpty)
    }
}

/// O que `-view` abre nos cursos que o aceitam, para as capturas das páginas dos cursos.
@MainActor
struct LaunchViewTests {
    /// `-view stages` no capítulo de receitas do Shell: o pipeline mais longo de cada idioma é
    /// o mesmo, de seis etapas, e a seção dele existe para a leitura rolar até ela.
    @Test(arguments: [AppLanguage.en, .pt])
    func shellStagesFindsTheLongestPipeline(_ language: AppLanguage) throws {
        let engine = CourseSpec.shell.language
        let chapter = try #require(try engine.loadCourse(language).chapter(id: "receitas"))
        let found = try #require(CodeUI.CourseModel.longestPipeline(in: chapter.text, engine: engine))
        #expect(found.example.pipeline?.stages.count == 6)
        let heading = try #require(found.heading)
        #expect(CourseSection.anchors(chapter.text)[heading] != nil)
    }

    /// Depois de as etapas aparecerem, a leitura rola até o bloco, que ela acha pelo exemplo: em
    /// todo capítulo com pipeline, ele é um dos blocos de código que a página desenha. Rolar só
    /// até o título deixava as etapas fora da janela em `argumentos` e `robustez`.
    @Test(arguments: [AppLanguage.en, .pt])
    func shellStagesBlockIsOnThePage(_ language: AppLanguage) throws {
        let engine = CourseSpec.shell.language
        var withPipeline = 0
        for chapter in try engine.loadCourse(language).chapters {
            guard let found = CodeUI.CourseModel.longestPipeline(in: chapter.text, engine: engine) else { continue }
            let blocks = CodeUI.ChapterSegment.parse(chapter.text).compactMap { segment in
                if case .code(let info, let body) = segment { engine.example(info: info, body: body) } else { nil }
            }
            #expect(blocks.contains(found.example), "\(chapter.id)")
            withPipeline += 1
        }
        #expect(withPipeline > 0)
    }

    /// As abas que `-view` aceita no navegador de bolso.
    @Test func browserTabsByName() {
        for name in ["tokens", "dom", "style", "boxes", "lines"] {
            #expect(BrowserUI.PocketLab.Tab(rawValue: name) != nil, "\(name)")
        }
    }
}
