import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Go3Core
import Go3Models

/// High-level typed endpoint methods wrapping `Go3APIClient` (`04-api-and-data-models.md`).
public struct Go3Endpoints: Sendable {
    public let client: Go3APIClient

    public init(client: Go3APIClient) {
        self.client = client
    }

    // MARK: - Platform Configuration, Menu, i18n & Time

    public func fetchConfiguration() async throws -> ConfigurationDocument {
        try await client.request(.get, path: "documents/CONFIGURATION/content")
    }

    public func fetchMenu() async throws -> MenuDocument {
        try await client.request(.get, path: "documents/MENU/content")
    }

    public func fetchTranslations(language: String) async throws -> [String: String] {
        try await client.request(
            .get,
            path: "translation",
            queryItems: [URLQueryItem(name: "lang", value: language)]
        )
    }

    public func fetchServerTime() async throws -> TimeInterval {
        struct TimeDTO: Decodable, Sendable {
            let time: TimeInterval?
            let timestamp: TimeInterval?
        }
        let dto: TimeDTO = try await client.request(.get, path: "time")
        return dto.timestamp ?? dto.time ?? Date().timeIntervalSince1970
    }

    public func fetchDiagnostic() async throws -> [String: String] {
        try await client.request(.get, path: "diagnostic")
    }

    // MARK: - Auth & Subscriber

    public func fetchSubscriber() async throws -> Subscriber {
        try await client.request(.get, path: "subscribers/detail")
    }

    public func loginWithPassword(login: String, password: String) async throws -> LoginResponse {
        struct Body: Encodable, Sendable {
            let login: String
            let password: String
        }
        return try await client.request(.post, path: "subscribers/login", body: Body(login: login, password: password))
    }

    public func loginWithApple(identityToken: String, authorizationCode: String?) async throws -> LoginResponse {
        struct Body: Encodable, Sendable {
            let token: String
            let authorizationCode: String?
            let ssoApp: String
        }
        return try await client.request(
            .post,
            path: "subscribers/login",
            body: Body(token: identityToken, authorizationCode: authorizationCode, ssoApp: "apple")
        )
    }

    public func authorizeMsisdn(msisdn: String) async throws -> String? {
        struct Body: Encodable, Sendable { let msisdn: String }
        struct Res: Decodable, Sendable { let uuid: String? }
        let res: Res = try await client.request(.post, path: "int/subscribers/msisdn/token", body: Body(msisdn: msisdn))
        return res.uuid
    }

    public func verifyMsisdn(code: String, uuid: String) async throws -> LoginResponse {
        struct Body: Encodable, Sendable { let code: String }
        return try await client.request(
            .post,
            path: "int/subscribers/msisdn/token",
            queryItems: [URLQueryItem(name: "uuid", value: uuid)],
            body: Body(code: code)
        )
    }

    public func verifyOneTimeCode(_ code: String) async throws -> LoginResponse {
        struct Body: Encodable, Sendable { let code: String }
        return try await client.request(.post, path: "devices/otc", body: Body(code: code))
    }

    public func requestTvPairingCode() async throws -> DevicePairingSession {
        try await client.request(.get, path: "devices/otc")
    }

    public func logout() async throws {
        try await client.sendVoid(.post, path: "subscribers/logout")
    }

    public func setLanguage(_ lang: String) async throws {
        struct Body: Encodable, Sendable { let lang: String }
        try await client.sendVoid(.put, path: "subscribers/lang", body: Body(lang: lang))
    }

    public func confirmAdultPin(_ pin: String) async throws {
        struct Body: Encodable, Sendable { let pin: String }
        try await client.sendVoid(.put, path: "subscribers/adult/pin", body: Body(pin: pin))
    }

    public func updateProfiling(dob: String, gender: String) async throws {
        struct Body: Encodable, Sendable {
            let dob: String
            let gender: String
        }
        try await client.sendVoid(.put, path: "subscribers/detail", body: Body(dob: dob, gender: gender))
    }

    // MARK: - Profiles

    public func fetchProfiles() async throws -> [Profile] {
        try await client.request(.get, path: "subscribers/profiles")
    }

    public func switchProfile(id: Go3ID) async throws -> Profile {
        try await client.request(.put, path: "subscribers/profiles/\(id)")
    }

    public func saveMediaLanguage(audio: String?, subtitles: String?) async throws {
        struct Body: Encodable, Sendable {
            let audio: String?
            let subtitles: String?
        }
        try await client.sendVoid(.put, path: "subscribers/profiles/languages", body: Body(audio: audio, subtitles: subtitles))
    }

    // MARK: - Catalog, Sections, Search & Detail

    public func fetchSections(categoryId: Go3ID? = nil) async throws -> [SectionContent] {
        var query: [URLQueryItem] = []
        if let categoryId {
            query.append(URLQueryItem(name: "categoryId", value: categoryId.description))
        }
        return try await client.request(.get, path: "products/sections/v2", queryItems: query)
    }

    public func fetchCatalog(firstResult: Int = 0, maxResults: Int = 40, categoryId: Go3ID? = nil) async throws -> PagedResponse<ProductSummary> {
        var query = [
            URLQueryItem(name: "firstResult", value: String(firstResult)),
            URLQueryItem(name: "maxResults", value: String(maxResults))
        ]
        if let categoryId {
            query.append(URLQueryItem(name: "categoryId", value: categoryId.description))
        }
        return try await client.request(.get, path: "products/vods/list", queryItems: query)
    }

    public func fetchProductDetail(id: Go3ID, type: ProductType? = nil) async throws -> ProductSummary {
        var query: [URLQueryItem] = []
        if let type {
            query.append(URLQueryItem(name: "type", value: type.rawValue))
        }
        return try await client.request(.get, path: "products/\(id)", queryItems: query)
    }

    public func fetchSeasons(serialId: Go3ID) async throws -> [Season] {
        try await client.request(.get, path: "products/vods/serials/\(serialId)/seasons")
    }

    public func fetchEpisodes(serialId: Go3ID, seasonId: Go3ID) async throws -> [Episode] {
        try await client.request(.get, path: "products/vods/serials/\(serialId)/seasons/\(seasonId)/episodes")
    }

    public func fetchRecommendations(itemId: Go3ID, profileUid: String?) async throws -> [ProductSummary] {
        var query: [URLQueryItem] = []
        if let profileUid {
            query.append(URLQueryItem(name: "profileUid", value: profileUid))
        }
        return try await client.request(.get, path: "int/items/\(itemId)/recommendations", queryItems: query)
    }

    public func search(query keyword: String, firstResult: Int = 0, maxResults: Int = 30) async throws -> PagedResponse<ProductSummary> {
        try await client.request(
            .get,
            path: "items/search",
            queryItems: [
                URLQueryItem(name: "query", value: keyword),
                URLQueryItem(name: "firstResult", value: String(firstResult)),
                URLQueryItem(name: "maxResults", value: String(maxResults))
            ]
        )
    }

    // MARK: - Live TV & EPG

    public func fetchLiveChannels() async throws -> [Channel] {
        try await client.request(.get, path: "products/lives")
    }

    public func fetchPrograms(channelIds: [Go3ID], sinceISO: String, tillISO: String) async throws -> [Program] {
        var query = channelIds.map { URLQueryItem(name: "liveId[]", value: $0.description) }
        query.append(URLQueryItem(name: "since", value: sinceISO))
        query.append(URLQueryItem(name: "till", value: tillISO))
        return try await client.request(.get, path: "products/lives/programmes", queryItems: query)
    }

    // MARK: - Bookmarks, Favourites, Reminders & Ratings

    public func fetchContinueWatching() async throws -> [ProductSummary] {
        try await client.request(.get, path: "subscribers/bookmarks/continue/watching/")
    }

    public func saveBookmark(itemId: Go3ID, playTimeSeconds: Double, durationSeconds: Double) async throws {
        struct Body: Encodable, Sendable {
            let itemId: Go3ID
            let playTime: Double
            let duration: Double
        }
        try await client.sendVoid(
            .post,
            path: "int/subscribers/bookmarks",
            queryItems: [URLQueryItem(name: "type", value: "WATCHED")],
            body: Body(itemId: itemId, playTime: playTimeSeconds, duration: durationSeconds)
        )
    }

    public func fetchFavourites() async throws -> [ProductSummary] {
        try await client.request(
            .get,
            path: "int/subscribers/bookmarks",
            queryItems: [URLQueryItem(name: "type", value: "FAVOURITE")]
        )
    }

    public func setFavourite(itemId: Go3ID, isFavourite: Bool) async throws {
        if isFavourite {
            struct Body: Encodable, Sendable { let itemId: Go3ID }
            try await client.sendVoid(
                .post,
                path: "int/subscribers/bookmarks",
                queryItems: [URLQueryItem(name: "type", value: "FAVOURITE")],
                body: Body(itemId: itemId)
            )
        } else {
            try await client.sendVoid(
                .delete,
                path: "int/subscribers/bookmarks",
                queryItems: [
                    URLQueryItem(name: "type", value: "FAVOURITE"),
                    URLQueryItem(name: "itemId", value: itemId.description)
                ]
            )
        }
    }

    public func fetchReminders() async throws -> [Reminder] {
        try await client.request(
            .get,
            path: "subscribers/bookmarks/reminders",
            queryItems: [URLQueryItem(name: "task", value: "ITEM_DETAILS")]
        )
    }

    public func fetchOrders() async throws -> [Order] {
        try await client.request(.get, path: "subscribers/payments")
    }

    public func rateItem(itemId: Go3ID, positive: Bool) async throws {
        struct Body: Encodable, Sendable {
            let productId: Go3ID
            let positive: Bool
        }
        try await client.sendVoid(.post, path: "int/ratings", body: Body(productId: itemId, positive: positive))
    }

    // MARK: - Playback & Concurrency

    public func checkStreamAvailability() async throws -> StreamAvailabilityResponse {
        try await client.request(.get, path: "products/videosessions/available")
    }

    public func fetchPlaylist(
        productId: Go3ID,
        videoType: String,
        mediumType: MediumType = .hlsHevc
    ) async throws -> StreamConfig {
        try await client.request(
            .get,
            path: "products/\(productId)/playlist",
            queryItems: [
                URLQueryItem(name: "videoType", value: videoType),
                URLQueryItem(name: "mediumType", value: mediumType.rawValue)
            ]
        )
    }

    public func prolongVideoSession(prolongUrl: String) async throws {
        try await client.sendVoid(.put, path: prolongUrl)
    }

    public func releaseVideoSession(prolongUrl: String) async throws {
        try await client.sendVoid(.delete, path: prolongUrl)
    }
}
