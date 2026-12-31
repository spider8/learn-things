import Foundation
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

    /// What a person types when copying the number the way the screen writes it.
    @Test func aTypedNumberMayHaveTheThousandsSeparator() throws {
        #expect(["16.383", "50.000", "1.234.567,5", "50000", " -1.000 ", "1,5", "1.5", "0.500", "1e3"].map(AppLanguage.pt.typedNumber)
            == [16383, 50000, 1_234_567.5, 50000, -1000, 1.5, 1.5, 0.5, 1000])
        #expect(["16,383", "50,000", "1,234,567.5", "1.5", "1,5", "16.383"].map(AppLanguage.en.typedNumber)
            == [16383, 50000, 1_234_567.5, 1.5, 1.5, 16.383])
        #expect(["", "abc", "1.23.456", "1.000.00", "12a", "nan"].map(AppLanguage.pt.typedNumber).allSatisfy { $0 == nil })
        for language in AppLanguage.allCases {
            for n in [7, 16383, 150_000, -2000] {
                #expect(language.typedNumber(language.number(n)) == Double(n))
                #expect(try TypedIntegerFormat(language).parseStrategy.parse(language.number(n)) == n)
            }
            #expect(throws: CocoaError.self) { try TypedIntegerFormat(language).parseStrategy.parse("1,5") }
        }
    }
}
