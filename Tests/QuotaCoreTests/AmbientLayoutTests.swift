import XCTest
@testable import QuotaCore

private extension AmbientRect {
    func moved(to x: Double) -> Self { var value = self; value.x = x; return value }
}
final class AmbientLayoutTests: XCTestCase {
    func testScreenFamiliesCapVisibleCards() {
        for (w, h) in [(1920.0,1080.0),(2560,1600),(3024,1964),(3440,1440),(5120,1440),(1080,1920),(1440,2560),(1024,768)] {
            let result = AmbientLayoutEngine.layout(width: w, height: h, providerCount: 6)
            XCTAssertEqual(result.orientation, h > w * 1.15 ? .portrait : .landscape)
            XCTAssertGreaterThan(result.hero.width, 0)
            XCTAssertGreaterThan(result.hero.height, 0)
            XCTAssertNotNil(result.rail)
            XCTAssertGreaterThan(result.itemsPerPage, 0)
            XCTAssertGreaterThanOrEqual(result.pageCount, 1)
            XCTAssertLessThanOrEqual(result.hero.x + result.hero.width, w + 0.01)
            XCTAssertLessThanOrEqual(result.rail!.y + result.rail!.height, h + 0.01)
        }
        let wide = AmbientLayoutEngine.layout(width: 5120, height: 1440, providerCount: 3)
        XCTAssertEqual(wide.hero.height, 1440 * AmbientLayoutEngine.heroHeightShare, accuracy: 0.5)
        XCTAssertGreaterThan(wide.hero.width, wide.rail!.width)
        XCTAssertLessThanOrEqual(wide.hero.width / wide.hero.height, 1.25)
        let small = AmbientLayoutEngine.layout(width: 430, height: 280, providerCount: 6, preview: true)
        XCTAssertNil(small.rail)
        XCTAssertTrue(small.preview)
        let narrowPortrait = AmbientLayoutEngine.layout(width: 540, height: 960, providerCount: 4)
        XCTAssertFalse(narrowPortrait.preview)
        XCTAssertNotNil(narrowPortrait.rail)
        let singlePortrait = AmbientLayoutEngine.layout(width: 540, height: 960, providerCount: 1)
        XCTAssertEqual(singlePortrait.hero.width, singlePortrait.hero.height)
        XCTAssertLessThanOrEqual(singlePortrait.hero.y + singlePortrait.hero.height, 960)
        let crowded = AmbientLayoutEngine.layout(width: 1024, height: 768, providerCount: 20)
        XCTAssertEqual(crowded.pageCount, 1)
    }
    func testLandscapeClockAndBottomRailGeometry() {
        for (w, h) in [(1920.0, 1080.0), (2560, 1600), (3024, 1964)] {
            for count in [1, 2, 3, 6] {
                let layout = AmbientLayoutEngine.layout(width: w, height: h, providerCount: count)
                XCTAssertEqual(layout.hero.y + layout.hero.height / 2, h / 2, accuracy: 0.001)
                XCTAssertEqual(layout.itemsPerPage, count - 1)
                let rail = layout.rail!
                XCTAssertEqual(rail.y + rail.height, layout.hero.y + layout.hero.height, accuracy: 0.001)
                XCTAssertGreaterThan(layout.clock.x, layout.hero.x + layout.hero.width)
                XCTAssertLessThan(layout.clock.y + layout.clock.height, rail.y)
                XCTAssertEqual(layout.pageCount, count == 1 ? 0 : 1)
            }
        }
    }
    func testPortraitReservesBothClockLinesAboveHero() {
        for (w, h) in [(540.0, 960.0), (1080, 1920), (1440, 2560)] {
            for count in [1, 2, 4] {
                let layout = AmbientLayoutEngine.layout(width: w, height: h, providerCount: count)
                XCTAssertGreaterThanOrEqual(layout.clock.height, layout.clock.width * 0.26)
                XCTAssertGreaterThan(layout.hero.y, layout.clock.y + layout.clock.height)
                XCTAssertLessThanOrEqual(layout.hero.y + layout.hero.height, h)
            }
        }
    }
    func testSingleSecondaryIsSquareAndEmptyRailKeepsHeroPosition() {
        for (w, h) in [(1920.0, 1080.0), (5120, 1440), (1080, 1920)] {
            let zero = AmbientLayoutEngine.layout(width: w, height: h, providerCount: 1)
            let one = AmbientLayoutEngine.layout(width: w, height: h, providerCount: 2)
            let two = AmbientLayoutEngine.layout(width: w, height: h, providerCount: 3)
            XCTAssertEqual(zero.hero, one.hero)
            XCTAssertEqual(one.hero, two.hero)
            XCTAssertEqual(zero.railDensity, .hidden)
            XCTAssertEqual(one.railDensity, .square)
            XCTAssertEqual(one.rail?.width, one.rail?.height)
            XCTAssertEqual(two.itemsPerPage, h > w * 1.15 ? 1 : 2)
            XCTAssertEqual(two.railDensity, h > w * 1.15 ? .square : .medium)
            XCTAssertEqual(two.pageCount, 1)
        }
    }
    func testLandscapeCompositionScalesWithLargeDisplays() {
        // A 1440-point-tall display must not keep the 1080p composition size.
        for (w, h) in [(1920.0, 1080.0), (2560, 1440), (3008, 1692), (3840, 2160), (5120, 2880)] {
            let layout = AmbientLayoutEngine.layout(width: w, height: h, providerCount: 3)
            XCTAssertEqual(layout.hero.height, h * AmbientLayoutEngine.heroHeightShare, accuracy: 0.5)
            let groupWidth = layout.rail!.x + layout.rail!.width - layout.hero.x
            XCTAssertGreaterThan(groupWidth / w, 0.68)
            XCTAssertLessThanOrEqual(layout.rail!.x + layout.rail!.width, w + 0.01)
            XCTAssertGreaterThanOrEqual(layout.hero.x, 0)
        }
        let portrait = AmbientLayoutEngine.layout(width: 2160, height: 3840, providerCount: 2)
        XCTAssertGreaterThan(portrait.hero.width / 2160, 0.8)
    }
    func testManySourcesShareOneListThatFitsEveryScreen() {
        for (w, h) in [(1512.0, 982.0), (2560, 1440), (3024, 1964), (5120, 2880), (5120, 1440), (1024, 768), (1080, 1920), (1440, 2560)] {
            let portrait = h > w * 1.15
            for count in 4...20 {
                let layout = AmbientLayoutEngine.layout(width: w, height: h, providerCount: count), rail = layout.rail!
                XCTAssertEqual(layout.railDensity, .list)
                XCTAssertEqual(layout.itemsPerPage, min(AmbientLayoutEngine.maximumRows, count - 1))
                // Rows may tighten when there are many, but never below what a name and a bar need.
                XCTAssertGreaterThan(rail.height / Double(layout.itemsPerPage) / (rail.width / 360), 31, "\(w)×\(h) with \(count)")
                XCTAssertGreaterThanOrEqual(min(rail.x, layout.hero.x, layout.hero.y), 0)
                XCTAssertLessThanOrEqual(rail.x + rail.width, w + 0.01); XCTAssertLessThanOrEqual(rail.y + rail.height, h + 0.01)
                XCTAssertEqual(rail.width, portrait ? layout.hero.width : layout.hero.width * 0.72, accuracy: 0.5)
                if !portrait { XCTAssertGreaterThan(rail.y - layout.clock.y, layout.hero.height * 0.25, "the clock keeps its place") }
            }
        }
        let wide = AmbientLayoutEngine.layout(width: 2560, height: 1440, providerCount: 7)
        XCTAssertGreaterThan((wide.rail!.x + wide.rail!.width - wide.hero.x) / 2560, 0.78)
        XCTAssertEqual(wide.hero, AmbientLayoutEngine.layout(width: 2560, height: 1440, providerCount: 2).hero.moved(to: wide.hero.x), "the featured card keeps its size")
    }
    func testBurnInBounds() {
        for step in 0..<1000 {
            let point = AmbientLayoutEngine.burnInOffset(at: Date(timeIntervalSince1970: Double(step * 240)), enabled: true)
            XCTAssertLessThanOrEqual(abs(point.x), 8)
            XCTAssertLessThanOrEqual(abs(point.y), 8)
        }
        XCTAssertEqual(AmbientLayoutEngine.burnInOffset(at: .now, enabled: false).x, 0)
    }
    func testLanguageDefaultsAndTimeFormatting() {
        XCTAssertEqual(AmbientPreferences().language, .english)
        XCTAssertEqual(AmbientPreferences().widgetLanguage, .english)
        XCTAssertEqual(AmbientPreferences().menuLanguage, .english)
        XCTAssertEqual(AmbientPreferences().saverLanguage, .english)
        let older = Data(#"{"language":"chinese","showClock":false}"#.utf8)
        let migrated = try! JSONDecoder().decode(AmbientPreferences.self, from: older)
        XCTAssertEqual(migrated.language, .chinese)
        XCTAssertEqual(migrated.widgetLanguage, .english)
        XCTAssertEqual(migrated.menuLanguage, .english)
        XCTAssertEqual(migrated.saverLanguage, .english)
        XCTAssertFalse(migrated.showClock)
        let date = Date(timeIntervalSince1970: 0)
        XCTAssertTrue(AmbientTimeText.time(date, format: .twentyFourHour).contains(":"))
        XCTAssertTrue(AmbientTimeText.time(date, format: .twelveHour, locale: Locale(identifier: "en_US")).contains("AM") ||
            AmbientTimeText.time(date, format: .twelveHour, locale: Locale(identifier: "en_US")).contains("PM"))
    }
}
