import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Go3Core
import Go3Models

public enum SessionTokenType: String, Codable, Sendable {
    case jwt = "jwt"
    case foToken = "fo-token"
}

public struct SessionTokens: Sendable, Equatable {
    public let token: String
    public let refreshToken: String?
    public let type: SessionTokenType

    public init(token: String, refreshToken: String? = nil, type: SessionTokenType? = nil) {
        self.token = token
        self.refreshToken = refreshToken
        self.type = type ?? (SessionUtilities.isJWT(token) ? .jwt : .foToken)
    }
}

public enum SessionUtilities {
    /// Checks 3-segment base64url JWT structure matching `@redge/go3-auth-lib` (`mod_3189`).
    public static func isJWT(_ token: String) -> Bool {
        let segments = token.split(separator: ".", omittingEmptySubsequences: false)
        return segments.count == 3 && segments.allSatisfy { !$0.isEmpty }
    }

    /// Extracts JWT `exp` Unix timestamp claim in seconds (`parseJwtExpiry`, `mod_3194`).
    public static func parseJWTExpiry(_ token: String) -> TimeInterval? {
        let segments = token.split(separator: ".", omittingEmptySubsequences: false)
        guard segments.count == 3 else { return nil }

        var base64 = String(segments[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }
        guard let data = Data(base64Encoded: base64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let exp = json["exp"] as? TimeInterval else {
            return nil
        }
        return exp
    }

    /// Proactive expiry buffer check (`shouldRefreshBeforeRequest`, `mod_3194`).
    public static func shouldRefreshBeforeRequest(
        accessToken: String,
        now: Date = Date(),
        leewaySeconds: TimeInterval = 60
    ) -> Bool {
        guard let exp = parseJWTExpiry(accessToken) else { return false }
        return now.timeIntervalSince1970 + leewaySeconds >= exp
    }
}

public enum RecoveryDecision: Sendable, Equatable {
    case retry
    case unavailable
    case none
}

public protocol SessionRefreshTransport: Sendable {
    func refreshJWT(refreshToken: String?, deviceUID: String) async throws -> SessionTokens
    func keepAliveHttpSession() async throws -> (statusCode: Int, ttlSeconds: TimeInterval?)
}

/// Manages dual `jwt` & legacy `fo-token` authentication state, proactive refresh,
/// single-flight 401 recovery, and `httpsession` keepalive backoff (`mod_3189`/`3192`/`3194`/`4127`).
public actor SessionActor {
    public static let legacyKeepaliveBackoffSeconds: [TimeInterval] = [1, 60, 180, 300, 600, 900]

    private let keychain: KeychainStore
    private let cookieStore: CookieStore
    private let deviceUID: String
    private var transport: (any SessionRefreshTransport)?

    private var currentTokens: SessionTokens?
    private var inFlightRefresh: Task<SessionTokens, Error>?
    private var keepaliveTask: Task<Void, Never>?
    private var onSessionEnded: (@Sendable () async -> Void)?

    public init(
        keychain: KeychainStore,
        cookieStore: CookieStore,
        deviceUID: String,
        onSessionEnded: (@Sendable () async -> Void)? = nil
    ) {
        self.keychain = keychain
        self.cookieStore = cookieStore
        self.deviceUID = deviceUID
        self.onSessionEnded = onSessionEnded

        if let savedToken = keychain.getString(forKey: .token), !savedToken.isEmpty {
            let savedRefresh = keychain.getString(forKey: .refreshToken)
            let savedType = keychain.getString(forKey: .tokenType).flatMap(SessionTokenType.init(rawValue:))
            self.currentTokens = SessionTokens(token: savedToken, refreshToken: savedRefresh, type: savedType)
        }
    }

    public func setTransport(_ transport: any SessionRefreshTransport) {
        self.transport = transport
    }

    public func setSessionEndedHandler(_ handler: @escaping @Sendable () async -> Void) {
        self.onSessionEnded = handler
    }

    public var isAuthenticated: Bool {
        currentTokens != nil
    }

    public var tokens: SessionTokens? {
        currentTokens
    }

    public func adoptLogin(_ tokens: SessionTokens, legacyTTLSeconds: TimeInterval? = nil) {
        currentTokens = tokens
        keychain.saveString(tokens.token, forKey: .token)
        keychain.saveString(tokens.type.rawValue, forKey: .tokenType)
        if let refresh = tokens.refreshToken {
            keychain.saveString(refresh, forKey: .refreshToken)
        } else {
            keychain.removeValue(forKey: .refreshToken)
        }

        if tokens.type == .foToken, let ttl = legacyTTLSeconds, ttl > 0 {
            startLegacyKeepalive(ttlSeconds: ttl)
        } else {
            stopLegacyKeepalive()
        }
    }

    public func rotateFrom(responseHeaders: [AnyHashable: Any], url: URL?) {
        cookieStore.storeSetCookieHeaders(responseHeaders, for: url)
    }

    public func prepareRequest(
        _ request: URLRequest,
        now: Date = Date()
    ) async throws -> URLRequest {
        var req = request
        guard let active = currentTokens else {
            return req
        }

        var activeToken = active
        if active.type == .jwt,
           SessionUtilities.shouldRefreshBeforeRequest(accessToken: active.token, now: now),
           transport != nil {
            if let refreshed = try? await performSingleFlightRefresh() {
                activeToken = refreshed
            }
        }

        switch activeToken.type {
        case .jwt:
            req.setValue("Bearer \(activeToken.token)", forHTTPHeaderField: HeaderType.authorization)
        case .foToken:
            req.setValue(activeToken.token, forHTTPHeaderField: HeaderType.authentication)
        }

        if let cookieHeader = cookieStore.cookieHeader() {
            req.setValue(cookieHeader, forHTTPHeaderField: HeaderType.cookie)
        }
        return req
    }

    /// Attempts single-flight token recovery on HTTP 401 (`session.recover` in `mod_1200`/`mod_3189`).
    public func recover(
        statusCode: Int,
        requestURL: URL?,
        errorCode: ErrorCode?,
        retryCount: Int
    ) async -> RecoveryDecision {
        let path = requestURL?.path.lowercased() ?? ""
        if path.contains("/login") || path.contains("/logout") {
            return .none
        }

        if let code = errorCode, code.requiresSessionEnd, statusCode != 401 || retryCount >= 1 {
            await clearSession(notify: true)
            return .unavailable
        }

        guard statusCode == 401, retryCount < 1 else {
            if let code = errorCode, code.requiresSessionEnd {
                await clearSession(notify: true)
                return .unavailable
            }
            return .none
        }

        guard let tokens = currentTokens, tokens.type == .jwt, transport != nil else {
            await clearSession(notify: true)
            return .unavailable
        }

        do {
            _ = try await performSingleFlightRefresh()
            return .retry
        } catch {
            await clearSession(notify: true)
            return .unavailable
        }
    }

    public func clearSession(notify: Bool = true) async {
        inFlightRefresh?.cancel()
        inFlightRefresh = nil
        stopLegacyKeepalive()
        currentTokens = nil
        keychain.removeValue(forKey: .token)
        keychain.removeValue(forKey: .refreshToken)
        keychain.removeValue(forKey: .tokenType)
        keychain.removeValue(forKey: .sessionCookie)
        cookieStore.clearAll()

        if notify, let handler = onSessionEnded {
            await handler()
        }
    }

    private func performSingleFlightRefresh() async throws -> SessionTokens {
        if let existing = inFlightRefresh {
            return try await existing.value
        }
        guard let transport else {
            throw ErrorCode.authenticationRequired
        }

        let refresh = currentTokens?.refreshToken
        let uid = deviceUID
        let task = Task<SessionTokens, Error> {
            try await transport.refreshJWT(refreshToken: refresh, deviceUID: uid)
        }
        inFlightRefresh = task
        defer { inFlightRefresh = nil }

        let next = try await task.value
        adoptLogin(next)
        return next
    }

    private func startLegacyKeepalive(ttlSeconds: TimeInterval) {
        keepaliveTask?.cancel()
        keepaliveTask = Task { [weak self] in
            var backoffIndex = 0
            var interval = max(15, ttlSeconds / 2.0)

            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                guard !Task.isCancelled, let self, let transport = await self.transport else { break }

                do {
                    let result = try await transport.keepAliveHttpSession()
                    if result.statusCode >= 500 {
                        let delay = Self.legacyKeepaliveBackoffSeconds[
                            min(backoffIndex, Self.legacyKeepaliveBackoffSeconds.count - 1)
                        ]
                        backoffIndex += 1
                        interval = delay
                    } else if result.statusCode == 401 {
                        await self.clearSession(notify: true)
                        break
                    } else {
                        backoffIndex = 0
                        interval = max(15, (result.ttlSeconds ?? ttlSeconds) / 2.0)
                    }
                } catch {
                    let delay = Self.legacyKeepaliveBackoffSeconds[
                        min(backoffIndex, Self.legacyKeepaliveBackoffSeconds.count - 1)
                    ]
                    backoffIndex += 1
                    interval = delay
                }
            }
        }
    }

    private func stopLegacyKeepalive() {
        keepaliveTask?.cancel()
        keepaliveTask = nil
    }
}
