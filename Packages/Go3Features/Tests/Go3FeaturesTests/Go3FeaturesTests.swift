import XCTest
@testable import Go3Features
import Go3Models

final class Go3FeaturesTests: XCTestCase {
    func testDeepLinkCommaSlugExtraction() {
        let vodURL = URL(string: "https://go3.lv/vod/some-great-movie,54321")!
        XCTAssertEqual(DeepLinkParser.parse(vodURL), .detail(id: .int(54321), type: .vod))

        let serialURL = URL(string: "https://go3.lv/series/best-show,98765")!
        XCTAssertEqual(DeepLinkParser.parse(serialURL), .detail(id: .int(98765), type: nil))

        let liveURL = URL(string: "https://go3.lv/tv/ltv1,77")!
        XCTAssertEqual(DeepLinkParser.parse(liveURL), .liveTV(channelId: .int(77)))

        let profilesURL = URL(string: "https://go3.lv/profiles")!
        XCTAssertEqual(DeepLinkParser.parse(profilesURL), .profiles)
    }
}
