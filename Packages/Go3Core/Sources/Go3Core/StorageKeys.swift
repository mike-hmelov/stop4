import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(Security)
import Security
#endif

/// Persistence keys aligned with Go3 Android `StorageKey` (mod_1345), scoped to tvOS capabilities.
public enum StorageKey: String, CaseIterable, Sendable {
    case appNotificationsToken = "APP_NOTIFICATIONS_TOKEN"
    case audioLanguage = "AUDIO_LANGUAGE"
    case braze = "BRAZE"
    case configuration = "CONFIGURATION"
    case daiFailDate = "DAI_FAIL_DATE"
    case deviceUid = "DEVICE_UID"
    case environment = "ENVIRONMENT"
    case i18n = "I18N"
    case ipressoContact = "IPRESSO_CONTACT"
    case isKidsMode = "IS_KIDS_MODE"
    case language = "LANGUAGE"
    case lastLoggedInUserId = "LAST_LOGGED_IN_USER_ID"
    case menu = "MENU"
    case profiles = "PROFILES"
    case profileUid = "PROFILE_UID"
    case profilingLastShown = "PROFILING_LAST_SHOWN"
    case refreshToken = "REFRESH_TOKEN"
    case restartRoute = "RESTART_ROUTE"
    case searchHistory = "SEARCH_HISTORY"
    case sessionCookie = "SESSION_COOKIE"
    case skipProfileSelection = "SKIP_PROFILE_SELECTION"
    case subscriber = "SUBSCRIBER"
    case subtitleLanguage = "SUBTITLE_LANGUAGE"
    case tcString = "TC_STRING"
    case token = "TOKEN"
    case tokenType = "TOKEN_TYPE"
    case topShelfItems = "TOP_SHELF_ITEMS"
}

/// Thread-safe Keychain store for sensitive auth tokens and device identity.
public final class KeychainStore: @unchecked Sendable {
    private let service: String
    private let lock = NSLock()
    #if !canImport(Security)
    private var memoryStore: [StorageKey: Data] = [:]
    #endif

    public init(service: String = "lv.tv3.go3.tvos") {
        self.service = service
    }

    public func saveString(_ value: String, forKey key: StorageKey) {
        saveData(Data(value.utf8), forKey: key)
    }

    public func getString(forKey key: StorageKey) -> String? {
        guard let data = getData(forKey: key) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func saveData(_ data: Data, forKey key: StorageKey) {
        lock.lock()
        defer { lock.unlock() }

        #if canImport(Security)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue
        ]
        SecItemDelete(query as CFDictionary)

        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(attributes as CFDictionary, nil)
        #else
        memoryStore[key] = data
        #endif
    }

    public func getData(forKey key: StorageKey) -> Data? {
        lock.lock()
        defer { lock.unlock() }

        #if canImport(Security)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return nil }
        return result as? Data
        #else
        return memoryStore[key]
        #endif
    }

    public func removeValue(forKey key: StorageKey) {
        lock.lock()
        defer { lock.unlock() }

        #if canImport(Security)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue
        ]
        SecItemDelete(query as CFDictionary)
        #else
        memoryStore.removeValue(forKey: key)
        #endif
    }
}

/// Non-sensitive preferences & offline snapshot store backed by UserDefaults (supports App Group sharing for Top Shelf).
public final class PreferencesStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(suiteName: String? = nil) {
        if let suiteName, let suite = UserDefaults(suiteName: suiteName) {
            self.defaults = suite
        } else {
            self.defaults = .standard
        }
    }

    public func setString(_ value: String?, forKey key: StorageKey) {
        defaults.set(value, forKey: key.rawValue)
    }

    public func string(forKey key: StorageKey) -> String? {
        defaults.string(forKey: key.rawValue)
    }

    public func setBool(_ value: Bool, forKey key: StorageKey) {
        defaults.set(value, forKey: key.rawValue)
    }

    public func bool(forKey key: StorageKey) -> Bool {
        defaults.bool(forKey: key.rawValue)
    }

    public func setDouble(_ value: Double, forKey key: StorageKey) {
        defaults.set(value, forKey: key.rawValue)
    }

    public func double(forKey key: StorageKey) -> Double {
        defaults.double(forKey: key.rawValue)
    }

    public func setCodable<T: Encodable>(_ value: T, forKey key: StorageKey) {
        if let data = try? encoder.encode(value) {
            defaults.set(data, forKey: key.rawValue)
        }
    }

    public func codable<T: Decodable>(_ type: T.Type, forKey key: StorageKey) -> T? {
        guard let data = defaults.data(forKey: key.rawValue) else { return nil }
        return try? decoder.decode(type, from: data)
    }

    public func remove(_ key: StorageKey) {
        defaults.removeObject(forKey: key.rawValue)
    }

    /// Generates or returns a stable per-device UID persisted across launches.
    public func stableDeviceUID(keychain: KeychainStore) -> String {
        if let existing = keychain.getString(forKey: .deviceUid), !existing.isEmpty {
            return existing
        }
        let generated = UUID().uuidString.lowercased()
        keychain.saveString(generated, forKey: .deviceUid)
        return generated
    }
}

/// Scoped HTTP cookie manager targeting `https://go3.lv` for `JSESSIONID`, `profile_uid`, and cache cookies.
public final class CookieStore: @unchecked Sendable {
    private let storage: HTTPCookieStorage
    private let origin: URL

    public init(storage: HTTPCookieStorage = .shared, origin: URL = URL(string: "https://go3.lv")!) {
        self.storage = storage
        self.origin = origin
    }

    public func cookies(for url: URL? = nil) -> [String: String] {
        let target = url ?? origin
        let items = storage.cookies(for: target) ?? []
        var result: [String: String] = [:]
        for cookie in items {
            result[cookie.name] = cookie.value
        }
        return result
    }

    public func cookieHeader(extraCookies: [String: String] = [:]) -> String? {
        var merged = cookies()
        for (k, v) in extraCookies {
            merged[k] = v
        }
        guard !merged.isEmpty else { return nil }
        return merged.sorted(by: { $0.key < $1.key })
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: "; ")
    }

    public func setCookie(name: String, value: String, maxAgeDays: Int? = nil, secure: Bool = true) {
        var props: [HTTPCookiePropertyKey: Any] = [
            .name: name,
            .value: value,
            .domain: origin.host ?? "go3.lv",
            .path: "/",
            .originURL: origin
        ]
        if secure {
            props[.secure] = "TRUE"
        }
        if let maxAgeDays {
            props[.expires] = Date().addingTimeInterval(TimeInterval(maxAgeDays * 86_400))
        }
        if let cookie = HTTPCookie(properties: props) {
            storage.setCookie(cookie)
        }
    }

    public func storeSetCookieHeaders(_ headerFields: [AnyHashable: Any], for url: URL? = nil) {
        let target = url ?? origin
        let stringHeaders = headerFields.reduce(into: [String: String]()) { acc, pair in
            if let k = pair.key as? String, let v = pair.value as? String {
                acc[k] = v
            }
        }
        let parsed = HTTPCookie.cookies(withResponseHeaderFields: stringHeaders, for: target)
        for cookie in parsed {
            storage.setCookie(cookie)
        }
    }

    public func clearAll() {
        for cookie in storage.cookies(for: origin) ?? [] {
            storage.deleteCookie(cookie)
        }
    }
}
