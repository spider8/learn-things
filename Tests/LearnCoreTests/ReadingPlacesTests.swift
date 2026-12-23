import Testing
@testable import LearnCore

struct ReadingPlacesTests {
    @Test func jumpingToTheEndIsNotReading() {
        var spot = ReadingSpot()
        let read = [spot.see(0...0.1, atEnd: false), spot.see(0.9...1, atEnd: true)]
        #expect(read == [false, false])
    }

    @Test func scrollingToTheEndCountsOnce() {
        var spot = ReadingSpot()
        let onTheWay = (0..<18).map { spot.see(Double($0) / 20...Double($0) / 20 + 0.1, atEnd: false) }
        #expect(!onTheWay.contains(true))
        // Quem desmarcou o capítulo e continua rolando no fim não o vê marcado de novo.
        let atTheEnd = [0.9...1, 0.88...0.98, 0.9...1].map { spot.see($0, atEnd: true) }
        #expect(atTheEnd == [true, false, false])
    }

    @Test func aChapterThatFitsTheWindowIsRead() {
        var spot = ReadingSpot()
        let read = spot.see(0...1.4, atEnd: true)
        #expect(read)
    }

    @Test func overlappingPartsCountOnce() {
        var coverage = ReadingCoverage()
        for range in [0...0.2, 0.1...0.3, 0.6...0.8, 0.25...0.4] { coverage.see(range) }
        #expect(abs(coverage.fraction - 0.6) < 0.0001)
    }

    @MainActor
    @Test func resettingTheCourseForgetsThePlaces() {
        let study = CourseStudy.none(.rust)
        study.readingPlaces["ownership"].offset = 900
        #expect(study.readingPlaces["ownership"].offset == 900)
        study.progressWasReset()
        #expect(study.readingPlaces["ownership"].offset == 0)
    }
}
