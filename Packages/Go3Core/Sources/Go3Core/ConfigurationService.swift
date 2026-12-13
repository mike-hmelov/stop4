import Foundation
import Observation

/// Remote platform settings parsed from `Document('CONFIGURATION')` (mod_1458).
public struct PlatformSettings: Codable, Sendable, Equatable {
    public struct AllowedLogErrors: Codable, Sendable, Equatable {
        public struct AppRules: Codable, Sendable, Equatable {
            public let logLevels: [String]?
            public let ignoredErrors: [String]?

            public init(logLevels: [String]? = nil, ignoredErrors: [String]? = nil) {
                self.logLevels = logLevels
                self.ignoredErrors = ignoredErrors
            }
        }

        public let app: AppRules?

        public init(app: AppRules? = nil) {
            self.app = app
        }
    }

    public let webviewAuthMode: String?
    public let profilingThreshold: Double?
    public let qoenixEnabled: Bool?
    public let npawAppAnalyticsDisabled: Bool?
    public let npawVideoAnalyticsDisabled: Bool?
    public let npawAdAnalyticsDisabled: Bool?
    public let allowedLogErrors: AllowedLogErrors?
    public let upsellStreamAddonBrowserUrl: String?
    public let cmpInfoUrl: String?
    public let cmpSpecificationUrl: String?
    public let cmpTenantUuid: String?

    public init(
        webviewAuthMode: String? = nil,
        profilingThreshold: Double? = nil,
        qoenixEnabled: Bool? = nil,
        npawAppAnalyticsDisabled: Bool? = nil,
        npawVideoAnalyticsDisabled: Bool? = nil,
        npawAdAnalyticsDisabled: Bool? = nil,
        allowedLogErrors: AllowedLogErrors? = nil,
        upsellStreamAddonBrowserUrl: String? = nil,
        cmpInfoUrl: String? = nil,
        cmpSpecificationUrl: String? = nil,
        cmpTenantUuid: String? = nil
    ) {
        self.webviewAuthMode = webviewAuthMode
        self.profilingThreshold = profilingThreshold
        self.qoenixEnabled = qoenixEnabled
        self.npawAppAnalyticsDisabled = npawAppAnalyticsDisabled
        self.npawVideoAnalyticsDisabled = npawVideoAnalyticsDisabled
        self.npawAdAnalyticsDisabled = npawAdAnalyticsDisabled
        self.allowedLogErrors = allowedLogErrors
        self.upsellStreamAddonBrowserUrl = upsellStreamAddonBrowserUrl
        self.cmpInfoUrl = cmpInfoUrl
        self.cmpSpecificationUrl = cmpSpecificationUrl
        self.cmpTenantUuid = cmpTenantUuid
    }
}

public struct ConfigurationDocument: Codable, Sendable, Equatable {
    public let platformSettings: PlatformSettings?
    public let broadpeakEnabledIos: Bool?
    public let bookmarkFavouriteFeatures: Bool?
    public let bookmarkRemindersFeatures: Bool?
    public let liveServicesFeatures: Bool?
    public let paymentFeatures: Bool?
    public let contactForm: Bool?
    public let subscriberAccountLoginEnabled: Bool?
    public let subscriberAccountEmailChange: Bool?
    public let subscriberAccountRemove: Bool?
    public let ipressoAuthorizationUrl: String?
    public let ipressoDiipActivityEndpoint: String?
    public let brazeApiKey: String?
    public let brazeEndpoint: String?

    enum CodingKeys: String, CodingKey {
        case platformSettings
        case broadpeakEnabledIos = "BROADPEAK_ENABLED_IOS"
        case bookmarkFavouriteFeatures = "BOOKMARK_FAVOURITE_FEATURES"
        case bookmarkRemindersFeatures = "BOOKMARK_REMINDERS_FEATURES"
        case liveServicesFeatures = "LIVE_SERVICES_FEATURES"
        case paymentFeatures = "PAYMENT_FEATURES"
        case contactForm = "CONTACT_FORM"
        case subscriberAccountLoginEnabled = "SUBSCRIBER_ACCOUNT_LOGIN_ENABLED"
        case subscriberAccountEmailChange = "SUBSCRIBER_ACCOUNT_EMAIL_CHANGE"
        case subscriberAccountRemove = "SUBSCRIBER_ACCOUNT_REMOVE"
        case ipressoAuthorizationUrl
        case ipressoDiipActivityEndpoint
        case brazeApiKey
        case brazeEndpoint
    }

    public init(
        platformSettings: PlatformSettings? = nil,
        broadpeakEnabledIos: Bool? = nil,
        bookmarkFavouriteFeatures: Bool? = nil,
        bookmarkRemindersFeatures: Bool? = nil,
        liveServicesFeatures: Bool? = nil,
        paymentFeatures: Bool? = nil,
        contactForm: Bool? = nil,
        subscriberAccountLoginEnabled: Bool? = nil,
        subscriberAccountEmailChange: Bool? = nil,
        subscriberAccountRemove: Bool? = nil,
        ipressoAuthorizationUrl: String? = nil,
        ipressoDiipActivityEndpoint: String? = nil,
        brazeApiKey: String? = nil,
        brazeEndpoint: String? = nil
    ) {
        self.platformSettings = platformSettings
        self.broadpeakEnabledIos = broadpeakEnabledIos
        self.bookmarkFavouriteFeatures = bookmarkFavouriteFeatures
        self.bookmarkRemindersFeatures = bookmarkRemindersFeatures
        self.liveServicesFeatures = liveServicesFeatures
        self.paymentFeatures = paymentFeatures
        self.contactForm = contactForm
        self.subscriberAccountLoginEnabled = subscriberAccountLoginEnabled
        self.subscriberAccountEmailChange = subscriberAccountEmailChange
        self.subscriberAccountRemove = subscriberAccountRemove
        self.ipressoAuthorizationUrl = ipressoAuthorizationUrl
        self.ipressoDiipActivityEndpoint = ipressoDiipActivityEndpoint
        self.brazeApiKey = brazeApiKey
        self.brazeEndpoint = brazeEndpoint
    }
}

/// Manages remote `CONFIGURATION` snapshot with automatic UserDefaults persistence for offline resilience.
@MainActor
@Observable
public final class ConfigurationService {
    public private(set) var document: ConfigurationDocument
    public private(set) var isFetched: Bool = false

    private let preferences: PreferencesStore

    public init(preferences: PreferencesStore) {
        self.preferences = preferences
        self.document = preferences.codable(ConfigurationDocument.self, forKey: .configuration)
            ?? ConfigurationDocument()
    }

    public func update(_ newDocument: ConfigurationDocument) {
        self.document = newDocument
        self.isFetched = true
        preferences.setCodable(newDocument, forKey: .configuration)
    }

    public var isBroadpeakEnabled: Bool {
        document.broadpeakEnabledIos ?? true
    }

    public var profilingThresholdSeconds: TimeInterval {
        document.platformSettings?.profilingThreshold ?? 86_400
    }

    public var isAppAnalyticsEnabled: Bool {
        !(document.platformSettings?.npawAppAnalyticsDisabled ?? false)
    }

    public var isVideoAnalyticsEnabled: Bool {
        !(document.platformSettings?.npawVideoAnalyticsDisabled ?? false)
    }
}
