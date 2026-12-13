import Foundation

/// HTTP header names aligned with `HeaderType` (`mod_1307`).
public enum HeaderType {
    public static let authentication = "API-Authentication"
    public static let appVersion = "API-AppVersion"
    public static let authorization = "Authorization"
    public static let contentType = "Content-Type"
    public static let cookie = "Cookie"
    public static let correlationId = "API-CorrelationId"
    public static let deviceInfo = "API-DeviceInfo"
    public static let deviceUid = "API-DeviceUid"
    public static let legacyDeviceUid = "Device-Uid"
    public static let profileAuthentication = "Profile-Authentication"
    public static let profileUid = "API-ProfileUid"
    public static let statsHash = "API-StatsHash"
    public static let modifiedAt = "API-ModifiedAt"
}

/// Cookie names scoped to `https://go3.lv` (`CookieName` — `mod_1293`).
public enum CookieName {
    public static let jsessionId = "JSESSIONID"
    public static let profileUid = "profile_uid"
    public static let cacheBookmarkFavourite = "cache_bookmark_favourite"
    public static let cacheBookmarkReminder = "cache_bookmark_reminder"
    public static let cacheBookmarkWatched = "cache_bookmark_watched"
}

/// Polymorphic backend product types (`ProductType` — `mod_1291` / `mod_4135`).
public enum ProductType: String, Codable, Sendable, CaseIterable {
    case banner = "BANNER"
    case banners = "BANNERS"
    case bundle = "BUNDLE"
    case bundles = "BUNDLES"
    case catchUp = "CATCH_UP"
    case category = "CATEGORY"
    case clip = "CLIP"
    case download = "DOWNLOAD"
    case episode = "EPISODE"
    case episodes = "EPISODES"
    case live = "LIVE"
    case lives = "LIVES"
    case nPvr = "N_PVR"
    case ppv = "PPV"
    case programme = "PROGRAMME"
    case programmes = "PROGRAMMES"
    case season = "SEASON"
    case seasons = "SEASONS"
    case section = "SECTION"
    case sections = "SECTIONS"
    case serial = "SERIAL"
    case series = "SERIES"
    case timeshift = "TIMESHIFT"
    case viewAll = "VIEW_ALL"
    case vod = "VOD"
    case vods = "VODS"
    case unknown

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self)) ?? ""
        self = ProductType(rawValue: raw) ?? .unknown
    }
}

public enum SubscriberTier: String, Codable, Sendable {
    case freemium = "FREEMIUM"
    case basic = "BASIC"
    case premium = "PREMIUM"
    case tier0 = "TIER_0"
    case tier1 = "TIER_1"
    case tier2 = "TIER_2"
    case unknown

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? ""
        self = SubscriberTier(rawValue: raw) ?? .unknown
    }
}

public enum MediumType: String, Codable, Sendable {
    case hls = "HLS"
    case hlsHevc = "HLS_HEVC"
    case dash = "DASH"
    case dashHevc = "DASH_HEVC"
    case mp4 = "MP4"
    case ss = "SS"
    case unknown

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? ""
        self = MediumType(rawValue: raw) ?? .unknown
    }
}

public enum SubtitleFormat: String, Codable, Sendable {
    case ttml = "application/ttml+xml"
    case webVtt = "text/vtt"
    case unknown

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? ""
        self = SubtitleFormat(rawValue: raw) ?? .unknown
    }
}

public enum BundleType: String, Codable, Sendable {
    case main = "MAIN"
    case addon = "ADDON"
    case optional = "OPTIONAL"
    case longTerm = "LONG_TERM"
    case unknown

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? ""
        self = BundleType(rawValue: raw) ?? .unknown
    }
}

/// Complete Go3 client & API error code enumeration aligned with `ErrorCode` (`mod_1300`).
public enum ErrorCode: String, Codable, Sendable, CaseIterable, Error {
    case appleSignupFailed = "APPLE_SIGNUP_FAILED"
    case audioNotExists = "AUDIO_NOT_EXISTS"
    case authenticationRequired = "AUTHENTICATION_REQUIRED"
    case blackoutContent = "BLACKOUT_CONTENT"
    case bundleNotExists = "BUNDLE_NOT_EXISTS"
    case bundleUpsellUnavailable = "BUNDLE_UPSELL_UNAVAILABLE"
    case configurationLoadFailed = "CONFIGURATION_LOAD_FAILED"
    case crmPaymentMethodNotAllowed = "CRM_PAYMENT_METHOD_NOT_ALLOWED"
    case deviceCodeExpiredOrNotExists = "DEVICE_CODE_EXPIRED_OR_NOT_EXISTS"
    case deviceIsRooted = "DEVICE_IS_ROOTED"
    case downloadItemsLimitExceeded = "DOWNLOAD_ITEMS_LIMIT_EXCEEDED"
    case downloadLimitPerAssetExceeded = "DOWNLOAD_LIMIT_PER_ASSET_EXCEEDED"
    case downloadLimitPerProviderAtSameTimeExceeded = "DOWNLOAD_LIMIT_PER_PROVIDER_AT_SAME_TIME_EXCEEDED"
    case drmRequirementsNotMet = "DRM_REQUIREMENTS_NOT_MET"
    case evergentResponseError = "EVERGENT_RESPONSE_ERROR"
    case generic = "GENERIC"
    case geoipFilterEuAndNotVerified = "GEOIP_FILTER_EU_AND_NOT_VERIFIED"
    case geoipFilterFailed = "GEOIP_FILTER_FAILED"
    case geoipFilterOutsideEuAndEea = "GEOIP_FILTER_OUTSIDE_EU_AND_EEA"
    case httpSessionExpired = "HTTP_SESSION_EXPIRED"
    case httpSessionLimitExceeded = "HTTP_SESSION_LIMIT_EXCEEDED"
    case initialRequestsFailed = "INITIAL_REQUESTS_FAILED"
    case itemNotAvailable = "ITEM_NOT_AVAILABLE"
    case itemNotPaid = "ITEM_NOT_PAID"
    case licenseRenewFailed = "LICENSE_RENEW_FAILED"
    case networkError = "NETWORK_ERROR"
    case paymentExists = "PAYMENT_EXISTS"
    case paymentMethodNotValid = "PAYMENT_METHOD_NOT_VALID"
    case playerAdStartTimeout = "PLAYER_AD_START_TIMEOUT"
    case playerGenericError = "PLAYER_GENERIC_ERROR"
    case playerLoadLicenseFailed = "PLAYER_LOAD_LICENSE_FAILED"
    case playerLoadManifestFailed = "PLAYER_LOAD_MANIFEST_FAILED"
    case playerLoadMovieFailed = "PLAYER_LOAD_MOVIE_FAILED"
    case playerRetryableError = "PLAYER_RETRYABLE_ERROR"
    case playerStartTimeout = "PLAYER_START_TIMEOUT"
    case playerTransferDegradation = "PLAYER_TRANSFER_DEGRADATION"
    case playlistLoadFailed = "PLAYLIST_LOAD_FAILED"
    case serverApiVersionError = "SERVER_API_VERSION_ERROR"
    case subscriberAlreadyLogged = "SUBSCRIBER_ALREADY_LOGGED"
    case subscriberNotActive = "SUBSCRIBER_NOT_ACTIVE"
    case subscriberNotRegistered = "SUBSCRIBER_NOT_REGISTERED"
    case subscriberTermsNotAccepted = "SUBSCRIBER_TERMS_NOT_ACCEPTED"
    case technicalError = "TECHNICAL_ERROR"
    case tokenExpiredInStream = "TOKEN_EXPIRED_IN_STREAM"
    case transferDegradation = "TRANSFER_DEGRADATION"
    case verificationCodeInvalid = "VERIFICATION_CODE_INVALID"
    case videoNotExists = "VIDEO_NOT_EXISTS"
    case videoSessionExpired = "VIDEO_SESSION_EXPIRED"
    case videoSessionInterrupted = "VIDEO_SESSION_INTERRUPTED"
    case videoSessionLimitExceeded = "VIDEO_SESSION_LIMIT_EXCEEDED"
    case watchingTooLong = "WATCHING_TOO_LONG"

    /// Session codes that require clearing local credentials per `mod_1200` interceptor.
    public var requiresSessionEnd: Bool {
        switch self {
        case .authenticationRequired, .httpSessionLimitExceeded, .httpSessionExpired, .subscriberNotActive:
            return true
        default:
            return false
        }
    }

    public var isStreamConcurrencyLimit: Bool {
        self == .videoSessionLimitExceeded
    }

    public var isRetryablePlayerError: Bool {
        switch self {
        case .playerRetryableError, .tokenExpiredInStream, .videoSessionExpired, .playerTransferDegradation:
            return true
        default:
            return false
        }
    }
}
