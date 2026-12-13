import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Go3Core
import Go3Models
import Go3Networking

/// NPAW / Youbora tvOS adapter honoring `mod_1986` app event whitelist and `mod_3716` live program updates.
public actor NpawAnalyticsAdapter: AnalyticsProvider {
    public static let whitelistedEventNames: Set<String> = [
        "APPLICATION_OPEN",
        "SET_REMINDER",
        "RATE_CONTENT",
        "APP_LANGUAGE_CHANGE",
        "ADD_TO_FAVOURITES",
        "CHANGE_PROFILE"
    ]

    private var isEnabled: Bool
    private var accountCode: String?

    public init(isEnabled: Bool = true, accountCode: String? = nil) {
        self.isEnabled = isEnabled
        self.accountCode = accountCode
    }

    public func configure(isEnabled: Bool, accountCode: String?) {
        self.isEnabled = isEnabled
        self.accountCode = accountCode
    }

    public func track(_ event: Go3AnalyticsEvent, timestamp: Date) async {
        guard isEnabled else { return }
        if case .liveProgramChanged(_) = event {
            // Integration hook: call NPAW tvOS SDK `reportLiveProgrammeChange(...)`
            return
        }
        guard Self.whitelistedEventNames.contains(event.eventName) else { return }
        // Integration hook: call NPAW tvOS SDK `reportEvent(event.eventName)`
        _ = (accountCode, timestamp)
    }

    public func setUserContext(subscriberId: Go3ID?, profileId: Go3ID?, deviceUID: String) async {
        // Integration hook: call NPAW `forceNewSession(deviceUID, subscriberId)`
        _ = (subscriberId, profileId, deviceUID)
    }
}

/// Braze tvOS SDK integration point matching `mod_1250` (`setUserData`, `logCustomEvent`).
public actor BrazeAnalyticsAdapter: AnalyticsProvider {
    private var apiKey: String?
    private var endpoint: String?

    public init(apiKey: String? = nil, endpoint: String? = nil) {
        self.apiKey = apiKey
        self.endpoint = endpoint
    }

    public func configure(apiKey: String?, endpoint: String?) {
        self.apiKey = apiKey
        self.endpoint = endpoint
    }

    public func track(_ event: Go3AnalyticsEvent, timestamp: Date) async {
        // Integration hook: `Braze.logCustomEvent(name: event.eventName, properties: ...)`
        _ = (apiKey, endpoint, timestamp)
    }

    public func setUserContext(subscriberId: Go3ID?, profileId: Go3ID?, deviceUID: String) async {
        if let id = subscriberId {
            // Integration hook: `Braze.changeUser(userId: id.description)`
            _ = (id, profileId, deviceUID)
        }
    }
}

/// Direct REST iPresso CRM client matching `mod_4115` (`authorizationUrl`, `diipActivityEndpoint`).
public actor IpressoAnalyticsAdapter: AnalyticsProvider {
    private let transport: any HTTPTransport
    private let preferences: PreferencesStore
    private var diipEndpoint: URL?
    private var authHeader: String?

    public init(transport: any HTTPTransport = URLSessionHTTPTransport(), preferences: PreferencesStore) {
        self.transport = transport
        self.preferences = preferences
    }

    public func configure(diipEndpointURL: String?, authToken: String?) {
        self.diipEndpoint = diipEndpointURL.flatMap(URL.init(string:))
        self.authHeader = authToken
    }

    public func track(_ event: Go3AnalyticsEvent, timestamp: Date) async {
        guard let url = diipEndpoint else { return }
        let contactId = preferences.string(forKey: .ipressoContact)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let authHeader {
            req.setValue(authHeader, forHTTPHeaderField: "Authorization")
        }
        let payload: [String: String] = [
            "event": event.eventName,
            "contactId": contactId ?? "",
            "timestamp": ISO8601DateFormatter().string(from: timestamp)
        ]
        req.httpBody = try? JSONEncoder().encode(payload)
        _ = try? await transport.send(req)
    }

    public func setUserContext(subscriberId: Go3ID?, profileId: Go3ID?, deviceUID: String) async {
        if let id = subscriberId {
            preferences.setString(id.description, forKey: .ipressoContact)
        }
    }
}
