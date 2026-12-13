import XCTest
@testable import Go3Player
import Go3Models

final class Go3PlayerTests: XCTestCase {
    func testDAITimelineBidirectionalConversion() {
        let breaks = [
            AdBreak(startMs: 0, durationMs: 30_000),        // Pre-roll: 30s at playback 0..30s
            AdBreak(startMs: 150_000, durationMs: 20_000)   // Mid-roll: 20s at playback 150..170s (content 120s)
        ]

        // Inside pre-roll -> clamps to 0 content ms
        XCTAssertEqual(DAITimelineMapper.playbackToContentMs(15_000, adBreaks: breaks), 0)
        // After pre-roll at 60s playback -> 30s content
        XCTAssertEqual(DAITimelineMapper.playbackToContentMs(60_000, adBreaks: breaks), 30_000)
        // Inside mid-roll at 160s playback -> clamps to 120s content
        XCTAssertEqual(DAITimelineMapper.playbackToContentMs(160_000, adBreaks: breaks), 120_000)
        // After mid-roll at 200s playback -> 150s content (200 - 50)
        XCTAssertEqual(DAITimelineMapper.playbackToContentMs(200_000, adBreaks: breaks), 150_000)

        // Reverse mapping
        XCTAssertEqual(DAITimelineMapper.contentToPlaybackMs(30_000, adBreaks: breaks), 60_000)
        XCTAssertEqual(DAITimelineMapper.contentToPlaybackMs(150_000, adBreaks: breaks), 200_000)
    }
}
