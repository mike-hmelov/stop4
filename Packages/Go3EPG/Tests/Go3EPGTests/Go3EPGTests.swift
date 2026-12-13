import XCTest
@testable import Go3EPG
import Go3Core
import Go3Models

final class Go3EPGTests: XCTestCase {
    func testHourRoundingAndGapSynthesis() async throws {
        struct MockDataSource: LiveManagerActor.DataSource {
            func fetchChannels() async throws -> [Channel] {
                [Channel(id: .int(1), title: "LTV1")]
            }

            func fetchPrograms(channelIds: [Go3ID], sinceISO: String, tillISO: String) async throws -> [Program] {
                [
                    Program(
                        id: .int(100),
                        channelId: .int(1),
                        title: "News",
                        since: "2026-12-13T10:30:00Z",
                        till: "2026-12-13T11:00:00Z",
                        sinceDateMs: 3_600_000 + 1_800_000,
                        tillDateMs: 7_200_000
                    )
                ]
            }
        }

        let timeService = TimeService()
        await timeService.synchronize(serverTimestampSeconds: 3_600 + 2_100, clientReference: Date())
        let manager = LiveManagerActor(dataSource: MockDataSource(), timeService: timeService)
        let channels = try await manager.loadChannels()
        XCTAssertEqual(channels.count, 1)

        let since = Date(timeIntervalSince1970: 3_600 + 300) // rounds down to 3600s
        let till = Date(timeIntervalSince1970: 7_200 + 300)  // rounds up to 10800s
        try await manager.ensurePrograms(for: [.int(1)], since: since, till: till)

        let list = await manager.programs(for: .int(1))
        // Leading gap [3600..5400], News [5400..7200], Trailing gap [7200..10800]
        XCTAssertEqual(list.count, 3)
        XCTAssertTrue(list[0].isEmptyPlaceholder)
        XCTAssertEqual(list[1].title, "News")
        XCTAssertTrue(list[2].isEmptyPlaceholder)
    }
}
