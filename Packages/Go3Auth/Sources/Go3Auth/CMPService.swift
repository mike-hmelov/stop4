import Foundation
import Go3Core
import Observation

/// Manages privacy consent persistence (`StorageKey.tcString`) matching `AppCmp` / `Cmp` (`mod_3447` / `mod_4086`).
@MainActor
@Observable
public final class CMPService {
    public private(set) var tcString: String?
    public private(set) var hasConsentChoice: Bool

    private let preferences: PreferencesStore

    public init(preferences: PreferencesStore) {
        self.preferences = preferences
        let stored = preferences.string(forKey: .tcString)
        self.tcString = stored
        self.hasConsentChoice = stored != nil
    }

    public func saveConsent(acceptedAll: Bool) {
        // Store structured TCF v2 token marker (`publisherCountryCode: PL` aligned with `mod_3447`)
        let token = acceptedAll ? "CMP_TCFV2_PL_ACCEPTED_ALL" : "CMP_TCFV2_PL_ESSENTIAL_ONLY"
        self.tcString = token
        self.hasConsentChoice = true
        preferences.setString(token, forKey: .tcString)
    }

    public func resetConsent() {
        tcString = nil
        hasConsentChoice = false
        preferences.remove(.tcString)
    }
}
