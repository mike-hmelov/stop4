import Foundation
import Go3Core
import Go3Models
import Go3Networking
import Observation

/// Validates 4-digit Adult PIN against `PUT /api/subscribers/adult/pin` (`mod_3559`, `mod_4127`).
@MainActor
@Observable
public final class AdultPinService {
    public private(set) var isValidating: Bool = false
    public private(set) var errorMessage: String?

    private let endpoints: Go3Endpoints

    public init(endpoints: Go3Endpoints) {
        self.endpoints = endpoints
    }

    public func verify(pin: String) async -> Bool {
        guard pin.count == 4, pin.allSatisfy(\.isNumber) else {
            errorMessage = ErrorCode.verificationCodeInvalid.rawValue
            return false
        }
        isValidating = true
        errorMessage = nil
        defer { isValidating = false }

        do {
            try await endpoints.confirmAdultPin(pin)
            return true
        } catch let apiError as Go3APIError {
            errorMessage = apiError.code.rawValue
            return false
        } catch {
            errorMessage = ErrorCode.technicalError.rawValue
            return false
        }
    }
}

/// Enforces FREEMIUM demographic profiling cooldown matching `mod_3910`.
public enum ProfilingGate {
    public static func isProfilingRequired(subscriber: Subscriber?, isKidsProfile: Bool) -> Bool {
        guard let subscriber, !isKidsProfile, subscriber.isFreemium else { return false }
        let missingDob = subscriber.dob?.isEmpty ?? true
        let missingGender = subscriber.gender?.isEmpty ?? true
        return missingDob || missingGender
    }

    public static func hasCooldownExpired(
        preferences: PreferencesStore,
        thresholdSeconds: TimeInterval,
        now: Date = Date()
    ) -> Bool {
        let lastShownMs = preferences.double(forKey: .profilingLastShown)
        guard lastShownMs > 0 else { return true }
        let elapsedSeconds = now.timeIntervalSince1970 - (lastShownMs / 1000.0)
        return elapsedSeconds >= thresholdSeconds
    }

    public static func markShown(preferences: PreferencesStore, now: Date = Date()) {
        preferences.setDouble(now.timeIntervalSince1970 * 1000.0, forKey: .profilingLastShown)
    }
}
