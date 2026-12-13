import XCTest
@testable import Go3Models

final class Go3ModelsTests: XCTestCase {
    func testErrorCodeCategorization() {
        XCTAssertTrue(ErrorCode.authenticationRequired.requiresSessionEnd)
        XCTAssertTrue(ErrorCode.httpSessionLimitExceeded.requiresSessionEnd)
        XCTAssertTrue(ErrorCode.httpSessionExpired.requiresSessionEnd)
        XCTAssertTrue(ErrorCode.subscriberNotActive.requiresSessionEnd)
        XCTAssertFalse(ErrorCode.networkError.requiresSessionEnd)
        XCTAssertTrue(ErrorCode.videoSessionLimitExceeded.isStreamConcurrencyLimit)
        XCTAssertTrue(ErrorCode.tokenExpiredInStream.isRetryablePlayerError)
    }

    func testProductSummaryFlexibleIDDecoding() throws {
        let json = """
        [
          {"id": 42190, "type": "VOD", "title": "Movie", "paid": true},
          {"id": "ch-ltv1", "type": "LIVE", "title": "LTV1", "paid": false}
        ]
        """
        let decoded = try JSONDecoder().decode([ProductSummary].self, from: Data(json.utf8))
        XCTAssertEqual(decoded.count, 2)
        XCTAssertEqual(decoded[0].id, .int(42190))
        XCTAssertEqual(decoded[0].type, .vod)
        XCTAssertEqual(decoded[1].id, .string("ch-ltv1"))
        XCTAssertEqual(decoded[1].type, .live)
    }
}
