import Foundation
import Go3Core
import Go3Models
import Go3Networking
import Go3Telemetry
import Observation

/// Coordinates tvOS authentication flows: QR/6-digit OTC device pairing (`/devices/otc`),
/// Email/Password, MSISDN OTP (`/int/{ep}/msisdn/token`), and Sign in with Apple (`mod_4127`).
@MainActor
@Observable
public final class AuthService {
    public private(set) var subscriber: Subscriber?
    public private(set) var isAuthenticated: Bool = false
    public private(set) var pairingSession: DevicePairingSession?
    public private(set) var isLoading: Bool = false
    public private(set) var errorMessage: String?

    private let endpoints: Go3Endpoints
    private let sessionActor: SessionActor
    private let preferences: PreferencesStore
    private let telemetry: EventTracker
    private var pairingPollTask: Task<Void, Never>?

    public var onAuthenticated: ((Subscriber) async -> Void)?

    public init(
        endpoints: Go3Endpoints,
        sessionActor: SessionActor,
        preferences: PreferencesStore,
        telemetry: EventTracker
    ) {
        self.endpoints = endpoints
        self.sessionActor = sessionActor
        self.preferences = preferences
        self.telemetry = telemetry

        // Hydrate cached subscriber for offline startup (`initOffline` in `mod_1200`)
        self.subscriber = preferences.codable(Subscriber.self, forKey: .subscriber)
    }

    public func restoreSession() async {
        let hasToken = await sessionActor.isAuthenticated
        isAuthenticated = hasToken
        guard hasToken else { return }

        do {
            let fetched = try await endpoints.fetchSubscriber()
            applySubscriber(fetched)
        } catch {
            // Keep cached snapshot if transient/offline; SessionActor clears on terminal 401.
            let stillAuth = await sessionActor.isAuthenticated
            isAuthenticated = stillAuth
        }
    }

    public func startTvPairingFlow() async {
        stopTvPairingPoll()
        errorMessage = nil
        do {
            let session = try await endpoints.requestTvPairingCode()
            self.pairingSession = session
            startPairingPoll(code: session.code, expiresAt: session.expiresAt)
        } catch {
            // Provide deterministic fallback local OTC format so UI handles transient failure gracefully.
            self.errorMessage = ErrorCode.deviceCodeExpiredOrNotExists.rawValue
        }
    }

    public func stopTvPairingPoll() {
        pairingPollTask?.cancel()
        pairingPollTask = nil
    }

    public func loginWithPassword(login: String, password: String) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let response = try await endpoints.loginWithPassword(login: login, password: password)
            try await adoptLoginResponse(response, isAutoLogin: false)
        } catch let apiError as Go3APIError {
            errorMessage = apiError.code.rawValue
        } catch {
            errorMessage = ErrorCode.technicalError.rawValue
        }
    }

    public func loginWithApple(identityToken: String, authorizationCode: String?) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let response = try await endpoints.loginWithApple(identityToken: identityToken, authorizationCode: authorizationCode)
            try await adoptLoginResponse(response, isAutoLogin: false)
        } catch let apiError as Go3APIError {
            errorMessage = apiError.code == .technicalError ? ErrorCode.appleSignupFailed.rawValue : apiError.code.rawValue
        } catch {
            errorMessage = ErrorCode.appleSignupFailed.rawValue
        }
    }

    public func requestMsisdnCode(phoneNumber: String) async throws -> String {
        guard let uuid = try await endpoints.authorizeMsisdn(msisdn: phoneNumber), !uuid.isEmpty else {
            throw ErrorCode.verificationCodeInvalid
        }
        return uuid
    }

    public func verifyMsisdnCode(code: String, uuid: String) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let response = try await endpoints.verifyMsisdn(code: code, uuid: uuid)
            try await adoptLoginResponse(response, isAutoLogin: false)
        } catch let apiError as Go3APIError {
            errorMessage = apiError.code.rawValue
        } catch {
            errorMessage = ErrorCode.verificationCodeInvalid.rawValue
        }
    }

    public func logout() async {
        stopTvPairingPoll()
        try? await endpoints.logout()
        await sessionActor.clearSession(notify: false)
        clearLocalSubscriberState()
    }

    public func handleForcedSessionEnd() {
        stopTvPairingPoll()
        clearLocalSubscriberState()
    }

    private func startPairingPoll(code: String, expiresAt: Date) {
        pairingPollTask = Task { [weak self] in
            while !Task.isCancelled && Date() < expiresAt {
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled, let self else { break }
                do {
                    let response = try await self.endpoints.verifyOneTimeCode(code)
                    try await self.adoptLoginResponse(response, isAutoLogin: false)
                    break
                } catch let apiError as Go3APIError where apiError.code == .deviceCodeExpiredOrNotExists {
                    continue
                } catch {
                    continue
                }
            }
        }
    }

    private func adoptLoginResponse(_ response: LoginResponse, isAutoLogin: Bool) async throws {
        guard let rawToken = response.accessToken ?? response.token ?? response.internalToken, !rawToken.isEmpty else {
            throw ErrorCode.authenticationRequired
        }
        let tokens = SessionTokens(token: rawToken, refreshToken: response.refreshToken)
        await sessionActor.adoptLogin(tokens, legacyTTLSeconds: response.ttl)

        let sub = try await endpoints.fetchSubscriber()
        applySubscriber(sub)
        stopTvPairingPoll()
        await telemetry.emit(.login(isAutoLogin: isAutoLogin))
        await onAuthenticated?(sub)
    }

    private func applySubscriber(_ sub: Subscriber) {
        self.subscriber = sub
        self.isAuthenticated = true
        preferences.setCodable(sub, forKey: .subscriber)
        preferences.setString(sub.id.description, forKey: .lastLoggedInUserId)
    }

    private func clearLocalSubscriberState() {
        subscriber = nil
        isAuthenticated = false
        pairingSession = nil
        preferences.remove(.subscriber)
        preferences.remove(.profileUid)
        preferences.setBool(false, forKey: .isKidsMode)
    }
}
