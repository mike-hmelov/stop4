import Foundation
import Go3Auth
import Go3Core
import Go3EPG
import Go3Features
import Go3Models
import Go3Networking
import Go3Player
import Go3Telemetry
import Observation

/// Central DI service registry mirroring `DependencyInjector` (`mod_1200`),
/// orchestrating online startup + offline snapshot fallback (`CONFIGURATION`, `MENU`, `I18N`, `SUBSCRIBER`, `PROFILES`).
@MainActor
@Observable
public final class DependencyContainer {
    public let environment: Go3Environment
    public let keychain: KeychainStore
    public let preferences: PreferencesStore
    public let cookieStore: CookieStore
    public let configurationService: ConfigurationService
    public let i18nService: I18nService
    public let timeService: TimeService
    public let sessionActor: SessionActor
    public let headerBuilder: HeaderBuilder
    public let apiClient: Go3APIClient
    public let endpoints: Go3Endpoints
    public let telemetry: EventTracker
    public let authService: AuthService
    public let profileService: ProfileService
    public let adultPinService: AdultPinService
    public let cmpService: CMPService
    public let liveManager: LiveManagerActor
    public let playerController: Go3PlayerController
    public let router: AppRouter

    public private(set) var menuDocument: MenuDocument
    public private(set) var isInitialized = false
    public private(set) var didBootOffline = false
    public private(set) var activeToastMessage: String?

    public init(environment: Go3Environment = .productionLV) {
        self.environment = environment
        self.keychain = KeychainStore()
        self.preferences = PreferencesStore(suiteName: environment.appGroupIdentifier)
        self.cookieStore = CookieStore(origin: environment.webOrigin)
        self.configurationService = ConfigurationService(preferences: preferences)
        self.i18nService = I18nService(preferences: preferences, supportedLanguages: environment.supportedLanguages)
        self.timeService = TimeService()

        let deviceUID = preferences.stableDeviceUID(keychain: keychain)
        self.sessionActor = SessionActor(keychain: keychain, cookieStore: cookieStore, deviceUID: deviceUID)
        self.headerBuilder = HeaderBuilder(deviceUID: deviceUID)
        self.apiClient = Go3APIClient(environment: environment, sessionActor: sessionActor, headerBuilder: headerBuilder)
        self.endpoints = Go3Endpoints(client: apiClient)

        let npaw = NpawAnalyticsAdapter()
        let braze = BrazeAnalyticsAdapter()
        let ipresso = IpressoAnalyticsAdapter(preferences: preferences)
        self.telemetry = EventTracker(preferences: preferences, providers: [npaw, braze, ipresso])

        self.authService = AuthService(
            endpoints: endpoints,
            sessionActor: sessionActor,
            preferences: preferences,
            telemetry: telemetry
        )
        self.profileService = ProfileService(
            endpoints: endpoints,
            preferences: preferences,
            cookieStore: cookieStore,
            telemetry: telemetry
        )
        self.adultPinService = AdultPinService(endpoints: endpoints)
        self.cmpService = CMPService(preferences: preferences)
        self.liveManager = LiveManagerActor(
            dataSource: LiveManagerActor.EndpointsDataSource(endpoints: endpoints),
            timeService: timeService
        )
        self.playerController = Go3PlayerController(
            endpoints: endpoints,
            preferences: preferences,
            headerBuilder: headerBuilder,
            configurationService: configurationService,
            telemetry: telemetry
        )
        self.router = AppRouter()
        self.menuDocument = preferences.codable(MenuDocument.self, forKey: .menu) ?? MenuDocument()
    }

    public func bootstrap() async {
        await apiClient.configureSessionTransport()
        await apiClient.setLanguage(i18nService.currentLanguage)

        await sessionActor.setSessionEndedHandler { [weak self] in
            Task { @MainActor in
                self?.authService.handleForcedSessionEnd()
            }
        }

        profileService.onProfileChanged = { [weak self] profile in
            await self?.syncMenu()
            await self?.syncContinueWatchingToTopShelf()
            _ = profile
        }

        authService.onAuthenticated = { [weak self] subscriber in
            guard let self else { return }
            await self.profileService.syncProfiles(subscriberActiveProfileId: subscriber.activeProfileId)
            await self.telemetry.setUserContext(
                subscriberId: subscriber.id,
                profileId: self.profileService.activeProfile?.id,
                deviceUID: self.headerBuilder.deviceUID
            )
            await self.syncMenu()
        }

        do {
            async let configFetch = endpoints.fetchConfiguration()
            async let serverTimeFetch = endpoints.fetchServerTime()
            async let menuFetch = endpoints.fetchMenu()
            async let i18nFetch = endpoints.fetchTranslations(language: i18nService.currentLanguage)

            let config = try await configFetch
            configurationService.update(config)

            if let ts = try? await serverTimeFetch {
                await timeService.synchronize(serverTimestampSeconds: ts)
            }
            if let menu = try? await menuFetch {
                self.menuDocument = menu
                preferences.setCodable(menu, forKey: .menu)
            }
            if let remoteDict = try? await i18nFetch {
                i18nService.applyRemoteTranslations(remoteDict)
            }

            await authService.restoreSession()
            if let sub = authService.subscriber {
                await profileService.syncProfiles(subscriberActiveProfileId: sub.activeProfileId)
                await telemetry.setUserContext(
                    subscriberId: sub.id,
                    profileId: profileService.activeProfile?.id,
                    deviceUID: headerBuilder.deviceUID
                )
            }
            await syncContinueWatchingToTopShelf()
            didBootOffline = false
        } catch {
            // Offline hydration fallback from cached snapshots (`initOffline` in `mod_1200`)
            didBootOffline = true
            showToast(i18nService.translate("common.loading"))
        }

        await telemetry.emit(.applicationOpen)
        isInitialized = true
    }

    public func syncMenu() async {
        if let menu = try? await endpoints.fetchMenu() {
            self.menuDocument = menu
            preferences.setCodable(menu, forKey: .menu)
        }
    }

    public func syncContinueWatchingToTopShelf() async {
        guard authService.isAuthenticated,
              let items = try? await endpoints.fetchContinueWatching() else { return }
        preferences.setCodable(Array(items.prefix(10)), forKey: .topShelfItems)
    }

    public func showToast(_ message: String, durationSeconds: TimeInterval = 3.0) {
        activeToastMessage = message
        Task {
            try? await Task.sleep(for: .seconds(durationSeconds))
            if activeToastMessage == message {
                activeToastMessage = nil
            }
        }
    }
}
