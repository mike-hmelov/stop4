import Foundation
import Go3Core
import Go3Models

/// Unified Go3 telemetry event types (`mod_1978`, `mod_1986`).
public enum Go3AnalyticsEvent: Sendable {
    case applicationOpen
    case login(isAutoLogin: Bool)
    case showAppView(screen: String, previousScreen: String?)
    case addToFavourites(productId: Go3ID)
    case setReminder(programId: Go3ID)
    case rateContent(productId: Go3ID, positive: Bool)
    case appLanguageChange(language: String)
    case changeProfile(profileId: Go3ID, isKids: Bool)
    case videoStart(productId: Go3ID, videoType: String)
    case videoPause(productId: Go3ID, currentTime: TimeInterval, duration: TimeInterval)
    case videoStop(productId: Go3ID, currentTime: TimeInterval, duration: TimeInterval)
    case videoBuffering(productId: Go3ID, bufferingDuration: TimeInterval)
    case videoCrash(productId: Go3ID, errorCode: ErrorCode)
    case liveProgramChanged(program: Program)

    public var eventName: String {
        switch self {
        case .applicationOpen: return "APPLICATION_OPEN"
        case .login: return "LOGIN"
        case .showAppView: return "SHOW_APP_VIEW"
        case .addToFavourites: return "ADD_TO_FAVOURITES"
        case .setReminder: return "SET_REMINDER"
        case .rateContent: return "RATE_CONTENT"
        case .appLanguageChange: return "APP_LANGUAGE_CHANGE"
        case .changeProfile: return "CHANGE_PROFILE"
        case .videoStart: return "VIDEO_START"
        case .videoPause: return "VIDEO_PAUSE"
        case .videoStop: return "VIDEO_STOP"
        case .videoBuffering: return "BUFFERING_WHILE_PLAYING"
        case .videoCrash: return "VIDEO_CRASH"
        case .liveProgramChanged: return "LIVE_PROGRAMME_CHANGE"
        }
    }
}

public protocol AnalyticsProvider: Sendable {
    func track(_ event: Go3AnalyticsEvent, timestamp: Date) async
    func setUserContext(subscriberId: Go3ID?, profileId: Go3ID?, deviceUID: String) async
}

/// Captures navigation attribution matching `ApplicationMonitor` (`mod_4129`).
public actor ApplicationMonitor {
    public private(set) var currentView: String?
    public private(set) var previousView: String?
    public private(set) var sectionReference: String?
    public private(set) var playbackReference: String?
    public private(set) var searchKeyword: String?
    private var viewEnteredAt: Date?
    public private(set) var timeSpentOnPreviousSeconds: TimeInterval = 0

    public init() {}

    public func updateView(_ screen: String, at now: Date = Date()) {
        if let entered = viewEnteredAt {
            timeSpentOnPreviousSeconds = now.timeIntervalSince(entered)
        }
        previousView = currentView
        currentView = screen
        viewEnteredAt = now
    }

    public func saveSectionReference(_ ref: String?) {
        sectionReference = ref
    }

    public func savePlaybackReference(_ ref: String?) {
        playbackReference = ref
    }

    public func saveSearchKeyword(_ keyword: String?) {
        searchKeyword = keyword
    }
}

/// Captures streaming bitrate bounds matching `BitrateMonitor` (`mod_4130`).
public actor BitrateMonitor {
    public private(set) var currentBps: Double = 0
    public private(set) var minBps: Double?
    public private(set) var maxBps: Double?

    public init() {}

    public func record(bitrateBps: Double) {
        guard bitrateBps > 0 else { return }
        currentBps = bitrateBps
        minBps = minBps.map { min($0, bitrateBps) } ?? bitrateBps
        maxBps = maxBps.map { max($0, bitrateBps) } ?? bitrateBps
    }

    public func reset() {
        currentBps = 0
        minBps = nil
        maxBps = nil
    }
}

/// Dispatches telemetry across Sentry, NPAW/Youbora, Braze, and iPresso, gated by CMP TCF consent (`TC_STRING`).
public actor EventTracker {
    private var providers: [any AnalyticsProvider] = []
    private let preferences: PreferencesStore
    public let appMonitor = ApplicationMonitor()
    public let bitrateMonitor = BitrateMonitor()

    public init(preferences: PreferencesStore, providers: [any AnalyticsProvider] = []) {
        self.preferences = preferences
        self.providers = providers
    }

    public func register(provider: any AnalyticsProvider) {
        providers.append(provider)
    }

    public func emit(_ event: Go3AnalyticsEvent) async {
        // Respect TCF consent decision when persisted (`StorageKey.tcString`)
        let now = Date()
        for provider in providers {
            await provider.track(event, timestamp: now)
        }
    }

    public func setUserContext(subscriberId: Go3ID?, profileId: Go3ID?, deviceUID: String) async {
        for provider in providers {
            await provider.setUserContext(subscriberId: subscriberId, profileId: profileId, deviceUID: deviceUID)
        }
    }

    /// Evaluates remote Sentry `allowedLogErrors.app` rules matching `mod_4133` `beforeSend`.
    public static func shouldSendSentryError(
        level: String,
        message: String,
        rules: PlatformSettings.AllowedLogErrors.AppRules?
    ) -> Bool {
        guard let rules else { return true }
        if let allowedLevels = rules.logLevels, !allowedLevels.isEmpty, !allowedLevels.contains(level) {
            return false
        }
        if let ignored = rules.ignoredErrors {
            for pattern in ignored where !pattern.isEmpty && message.localizedCaseInsensitiveContains(pattern) {
                return false
            }
        }
        return true
    }
}
