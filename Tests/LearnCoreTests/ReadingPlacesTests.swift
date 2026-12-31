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
        // Whoever unmarked the chapter and keeps scrolling at the end doesn't see it marked again.
        let atTheEnd = [0.9...1, 0.88...0.98, 0.9...1].map { spot.see($0, atEnd: true) }
        #expect(atTheEnd == [true, false, false])
    }

    @Test func aChapterThatFitsTheWindowIsRead() {
        var spot = ReadingSpot()
        let read = spot.see(0...1.4, atEnd: true)
        #expect(read)
    }

    /// Just opened, the page is still short: the figures have no width, and the screen shows almost
    /// half of it.
    @Test func whatWasSeenBeforeThePageGrewIsNotAFraction() {
        var spot = ReadingSpot()
        let opening = spot.see(0...700, height: 1500, atEnd: false)
        let skippedToTheEnd = spot.see(5300...6000, height: 6000, atEnd: true)
        #expect(!opening && !skippedToTheEnd)
        for top in stride(from: 700.0, to: 4000, by: 600) { _ = spot.see(top...top + 700, height: 6000, atEnd: false) }
        let read = spot.see(5300...6000, height: 6000, atEnd: true)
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
