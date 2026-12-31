import Testing
import TCPCore
import PieceCore
import LearnCore

/// The Welcome screen counts the pieces with `items`, without loading the course: it must give the same list.
@Test(arguments: AppLanguage.allCases, Part.allCases)
func itemsMatchTheLoadedBook(_ language: AppLanguage, _ part: Part) throws {
    let resources = StackSources.resourceDirectory
    let book = try CheckpointBook.load(from: resources, sources: StackSources.load(from: resources), part: part, language: language)
    let items = try CheckpointBook.items(from: resources, part: part, language: language)
    #expect(items == book.checkpoints.map { CourseItem(id: $0.id, title: $0.title) })
}
