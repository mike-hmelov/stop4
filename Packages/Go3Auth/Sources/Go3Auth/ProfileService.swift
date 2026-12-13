import Foundation
import Go3Core
import Go3Models
import Go3Networking
import Go3Telemetry
import Observation

/// Manages multi-profile selection, 365-day `profile_uid` cookie (`mod_3913`),
/// `API-ProfileUid` header updates, and Kids theme switching (`mod_4125`, `mod_3244`).
@MainActor
@Observable
public final class ProfileService {
    public private(set) var profiles: [Profile] = []
    public private(set) var activeProfile: Profile?
    public private(set) var isKidsMode: Bool = false

    private let endpoints: Go3Endpoints
    private let preferences: PreferencesStore
    private let cookieStore: CookieStore
    private let telemetry: EventTracker

    public var onProfileChanged: ((Profile) async -> Void)?

    public init(
        endpoints: Go3Endpoints,
        preferences: PreferencesStore,
        cookieStore: CookieStore,
        telemetry: EventTracker
    ) {
        self.endpoints = endpoints
        self.preferences = preferences
        self.cookieStore = cookieStore
        self.telemetry = telemetry

        let cached = preferences.codable([Profile].self, forKey: .profiles) ?? []
        self.profiles = cached
        self.isKidsMode = preferences.bool(forKey: .isKidsMode)

        if let savedUID = preferences.string(forKey: .profileUid),
           let match = cached.first(where: { $0.uid == savedUID }) {
            self.activeProfile = match
        }
    }

    public func syncProfiles(subscriberActiveProfileId: Go3ID?) async {
        do {
            let fetched = try await endpoints.fetchProfiles()
            self.profiles = fetched
            preferences.setCodable(fetched, forKey: .profiles)

            let target = fetched.first(where: { $0.id == subscriberActiveProfileId })
                ?? fetched.first(where: { $0.uid == preferences.string(forKey: .profileUid) })
                ?? fetched.first
            if let target {
                await applySelection(target, notifyBackend: false)
            }
        } catch {}
    }

    public func selectProfile(_ profile: Profile) async {
        await applySelection(profile, notifyBackend: true)
    }

    public var shouldPromptProfilePickerOnLaunch: Bool {
        !preferences.bool(forKey: .skipProfileSelection) && profiles.count > 1
    }

    private func applySelection(_ profile: Profile, notifyBackend: Bool) async {
        if notifyBackend {
            _ = try? await endpoints.switchProfile(id: profile.id)
        }
        activeProfile = profile
        isKidsMode = profile.kids
        preferences.setString(profile.uid, forKey: .profileUid)
        preferences.setBool(profile.kids, forKey: .isKidsMode)
        cookieStore.setCookie(name: CookieName.profileUid, value: profile.uid, maxAgeDays: 365)
        await endpoints.client.setProfileUID(profile.uid)
        await telemetry.emit(.changeProfile(profileId: profile.id, isKids: profile.kids))
        await onProfileChanged?(profile)
    }
}
