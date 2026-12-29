import LearnCore
import Testing

struct CountsTests {
    @Test func oneIsSingularAndTheRestIsPlural() {
        #expect([0, 1, 2].map { AppLanguage.pt.many($0, "row", "rows", "linha", "linhas") } == ["0 linhas", "1 linha", "2 linhas"])
        #expect([0, 1, 2].map { AppLanguage.en.many($0, "row", "rows", "linha", "linhas") } == ["0 rows", "1 row", "2 rows"])
        #expect(AppLanguage.pt.noun(1, "is", "are", "é", "são") == "é")
    }

    @Test func thousandsFollowTheLanguage() {
        #expect(AppLanguage.pt.number(1500) == "1.500")
        #expect(AppLanguage.en.many(1500, "byte", "bytes", "byte", "bytes") == "1,500 bytes")
    }
}
