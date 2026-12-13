import Foundation

/// Immutable build and tenant configuration for Go3 Latvia on Apple TV (tvOS).
public struct Go3Environment: Sendable, Equatable {
    public let baseURL: URL
    public let webOrigin: URL
    public let defaultTenant: String
    public let countryCode: String
    public let environmentName: String
    public let supportedLanguages: [String]
    public let appGroupIdentifier: String
    public let features: FeatureFlags

    public struct FeatureFlags: Sendable, Equatable {
        /// tvOS treats local media storage as purgeable cache; offline downloads are permanently omitted.
        public let areDownloadsEnabled: Bool
        public let isAgeConfirmEnabled: Bool
        public let isMsisdnLoginEnabled: Bool
        public let isOnboardingEnabled: Bool
        public let isParentalPictogramEnabled: Bool
        public let isBroadpeakEnabledByDefault: Bool

        public init(
            areDownloadsEnabled: Bool = false,
            isAgeConfirmEnabled: Bool = true,
            isMsisdnLoginEnabled: Bool = true,
            isOnboardingEnabled: Bool = false,
            isParentalPictogramEnabled: Bool = true,
            isBroadpeakEnabledByDefault: Bool = true
        ) {
            self.areDownloadsEnabled = areDownloadsEnabled
            self.isAgeConfirmEnabled = isAgeConfirmEnabled
            self.isMsisdnLoginEnabled = isMsisdnLoginEnabled
            self.isOnboardingEnabled = isOnboardingEnabled
            self.isParentalPictogramEnabled = isParentalPictogramEnabled
            self.isBroadpeakEnabledByDefault = isBroadpeakEnabledByDefault
        }
    }

    public init(
        baseURL: URL = URL(string: "https://go3.lv/api")!,
        webOrigin: URL = URL(string: "https://go3.lv")!,
        defaultTenant: String = "OM_LV",
        countryCode: String = "LV",
        environmentName: String = "prod-lv",
        supportedLanguages: [String] = ["lv", "en", "ru", "lt", "ee"],
        appGroupIdentifier: String = "group.lv.tv3.go3.tvos",
        features: FeatureFlags = FeatureFlags()
    ) {
        self.baseURL = baseURL
        self.webOrigin = webOrigin
        self.defaultTenant = defaultTenant
        self.countryCode = countryCode
        self.environmentName = environmentName
        self.supportedLanguages = supportedLanguages
        self.appGroupIdentifier = appGroupIdentifier
        self.features = features
    }

    public static let productionLV = Go3Environment()
}
