import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import Go3Networking
import Go3Core
import Go3Models

final class Go3NetworkingTests: XCTestCase {
    func testJWTDetectionAndExpiryBuffer() {
        let payloadDict: [String: Any] = ["sub": "123", "exp": 2_000_000_000]
        let payloadData = try! JSONSerialization.data(withJSONObject: payloadDict)
        let b64 = payloadData.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let jwt = "eyJhbGciOiJIUzI1NiJ9.\(b64).sig"

        XCTAssertTrue(SessionUtilities.isJWT(jwt))
        XCTAssertFalse(SessionUtilities.isJWT("legacy_fo_token"))
        XCTAssertEqual(SessionUtilities.parseJWTExpiry(jwt), 2_000_000_000)
        XCTAssertFalse(SessionUtilities.shouldRefreshBeforeRequest(accessToken: jwt, now: Date(timeIntervalSince1970: 1_999_999_000)))
        XCTAssertTrue(SessionUtilities.shouldRefreshBeforeRequest(accessToken: jwt, now: Date(timeIntervalSince1970: 1_999_999_950)))
    }

    func testSingleFlight401RefreshAndHeaderInjection() async throws {
        actor MockTransport: HTTPTransport {
            var requests: [URLRequest] = []
            var refreshCount = 0

            func send(_ request: URLRequest) async throws -> HTTPResponseData {
                requests.append(request)
                let path = request.url?.path ?? ""

                if path.hasSuffix("/refresh") {
                    refreshCount += 1
                    let body = #"{"accessToken":"a.b.c","refreshToken":"new-r"}"#
                    return HTTPResponseData(data: Data(body.utf8), statusCode: 200, url: request.url)
                }

                let auth = request.value(forHTTPHeaderField: HeaderType.authorization)
                if auth == "Bearer old.tok.val" {
                    let err = #"{"code":"AUTHENTICATION_REQUIRED"}"#
                    return HTTPResponseData(data: Data(err.utf8), statusCode: 401, url: request.url)
                }
                let ok = #"{"ok":true}"#
                return HTTPResponseData(data: Data(ok.utf8), statusCode: 200, url: request.url)
            }
        }

        let keychain = KeychainStore(service: "Go3NetworkingTests.\(UUID().uuidString)")
        let cookieStore = CookieStore()
        let session = SessionActor(keychain: keychain, cookieStore: cookieStore, deviceUID: "dev-123")
        await session.adoptLogin(SessionTokens(token: "old.tok.val", refreshToken: "r1", type: .jwt))

        let transport = MockTransport()
        let headers = HeaderBuilder(deviceUID: "dev-123", appVersion: "2.6.5", deviceInfoString: "AppleTV")
        let client = Go3APIClient(sessionActor: session, transport: transport, headerBuilder: headers)
        await client.configureSessionTransport()
        await client.setProfileUID("prof-9")

        struct Ping: Decodable, Sendable { let ok: Bool }
        let res: Ping = try await client.request(.get, path: "diagnostic")
        XCTAssertTrue(res.ok)
        let refreshCalls = await transport.refreshCount
        XCTAssertEqual(refreshCalls, 1)

        let capturedRequests = await transport.requests
        let firstReq = try XCTUnwrap(capturedRequests.first)
        XCTAssertEqual(firstReq.value(forHTTPHeaderField: HeaderType.deviceUid), "dev-123")
        XCTAssertEqual(firstReq.value(forHTTPHeaderField: HeaderType.profileUid), "prof-9")
        XCTAssertTrue(firstReq.url?.query?.contains("tenant=OM_LV") ?? false)
    }
}
