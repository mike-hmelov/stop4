import XCTest
@testable import Go3Core

final class Go3CoreTests: XCTestCase {
    @MainActor
    func testI18nInterpolationAndRemoteMerge() {
        let suite = "Go3CoreTests.\(UUID().uuidString)"
        let prefs = PreferencesStore(suiteName: suite)
        let i18n = I18nService(preferences: prefs)
        i18n.setLanguage("en")
        i18n.applyRemoteTranslations([
            "welcome.greeting": "Hello {name}, welcome to {service}!"
        ])

        let formatted = i18n.translate("welcome.greeting", params: ["name": "Janis", "service": "Go3"])
        XCTAssertEqual(formatted, "Hello Janis, welcome to Go3!")
    }

    func testTimeServiceOffsetSynchronization() async {
        let timeService = TimeService()
        let ref = Date(timeIntervalSince1970: 1_000_000)
        await timeService.synchronize(serverTimestampSeconds: 1_000_030, clientReference: ref)

        let synced = await timeService.nowDate(clientReference: ref)
        XCTAssertEqual(synced.timeIntervalSince1970, 1_000_030, accuracy: 0.001)

        let between = await timeService.isNowBetweenDates(
            since: Date(timeIntervalSince1970: 1_000_000),
            till: Date(timeIntervalSince1970: 1_000_060),
            clientReference: ref
        )
        XCTAssertTrue(between)
    }
}
