import Testing
import LearnCore
import SQLCore

/// As Boas-vindas contam os exercícios do guia sem decodificar o texto: tem de dar os mesmos ids,
/// na mesma ordem, que o guia carregado, inclusive os que estão dentro de um destaque.
@Test(arguments: AppLanguage.allCases)
func guideExerciseIDsMatchTheLoadedGuide(_ language: AppLanguage) throws {
    let content = ResourceLocator.content(language)
    let guide = try Guide.load(from: content)
    let ids = try Guide.exerciseIDs(from: content)
    #expect(ids == guide.chapters.flatMap { $0.exercises.map(\.id) })
    #expect(!ids.isEmpty)
}
