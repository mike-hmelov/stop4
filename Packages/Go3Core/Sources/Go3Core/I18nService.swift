import Foundation
import Observation

/// Runtime localization engine replicating Go3's `I18n` service (mod_1462).
/// Supports `lv`, `en`, `ru`, `lt`, `ee`, remote `/translation` overrides, and `{varName}` interpolation.
@MainActor
@Observable
public final class I18nService {
    public private(set) var currentLanguage: String
    public private(set) var translations: [String: String]
    public let supportedLanguages: [String]

    private let preferences: PreferencesStore

    public init(
        preferences: PreferencesStore,
        supportedLanguages: [String] = ["lv", "en", "ru", "lt", "ee"]
    ) {
        self.preferences = preferences
        self.supportedLanguages = supportedLanguages

        let saved = preferences.string(forKey: .language)
        let systemLang = Locale.preferredLanguages.first?
            .split(separator: "-")
            .first
            .map(String.init)
            .map { $0 == "et" ? "ee" : $0 } // Estonian maps to Go3 `ee`

        let resolvedLanguage: String
        if let saved, supportedLanguages.contains(saved) {
            resolvedLanguage = saved
        } else if let systemLang, supportedLanguages.contains(systemLang) {
            resolvedLanguage = systemLang
        } else {
            resolvedLanguage = "lv"
        }

        let cached = preferences.codable([String: String].self, forKey: .i18n) ?? [:]
        self.currentLanguage = resolvedLanguage
        self.translations = Self.defaultTranslations(for: resolvedLanguage).merging(cached) { _, remote in remote }
    }

    public func setLanguage(_ language: String) {
        let normalized = supportedLanguages.contains(language) ? language : "lv"
        currentLanguage = normalized
        preferences.setString(normalized, forKey: .language)
        translations = Self.defaultTranslations(for: normalized)
    }

    public func applyRemoteTranslations(_ remote: [String: String]) {
        guard !remote.isEmpty else { return }
        translations.merge(remote) { _, new in new }
        preferences.setCodable(translations, forKey: .i18n)
    }

    public func exists(_ key: String) -> Bool {
        translations[key] != nil
    }

    public func translate(_ key: String, params: [String: String] = [:]) -> String {
        var template = translations[key] ?? key
        for (name, value) in params {
            template = template.replacingOccurrences(of: "{\(name)}", with: value)
        }
        return template
    }

    public var currentLocale: Locale {
        let identifier = currentLanguage == "ee" ? "et_EE" : currentLanguage
        return Locale(identifier: identifier)
    }

    private static func defaultTranslations(for lang: String) -> [String: String] {
        switch lang {
        case "en":
            return [
                "common.ok": "OK",
                "common.cancel": "Cancel",
                "common.retry": "Retry",
                "common.back": "Back",
                "common.loading": "Loading...",
                "auth.qr.title": "Sign in to Go3",
                "auth.qr.subtitle": "Scan the QR code with your phone or enter the 6-digit code in the Go3 app",
                "auth.password": "Sign in with Email & Password",
                "auth.msisdn": "Sign in with Phone Number",
                "player.skipIntro": "Skip Intro",
                "player.skipRecap": "Skip Recap",
                "player.nextEpisode": "Next Episode",
                "player.catchupUnavailable": "Catch-up is unavailable for this program",
                "stream.limit.title": "Stream Limit Reached",
                "stream.limit.message": "Too many active streams on your account. Stop playback on another device and try again.",
                "pin.title": "Enter Adult PIN"
            ]
        case "ru":
            return [
                "common.ok": "ОК",
                "common.cancel": "Отмена",
                "common.retry": "Повторить",
                "auth.qr.title": "Войти в Go3",
                "player.skipIntro": "Пропустить заставку",
                "player.skipRecap": "Пропустить повтор",
                "player.nextEpisode": "Следующая серия",
                "pin.title": "Введите ПИН-код"
            ]
        case "lt":
            return [
                "common.ok": "Gerai",
                "common.cancel": "Atšaukti",
                "common.retry": "Bandyti dar kartą",
                "auth.qr.title": "Prisijungti prie Go3",
                "player.skipIntro": "Praleisti įžangą",
                "player.nextEpisode": "Kita serija",
                "pin.title": "Įveskite PIN kodą"
            ]
        case "ee":
            return [
                "common.ok": "OK",
                "common.cancel": "Tühista",
                "common.retry": "Proovi uuesti",
                "auth.qr.title": "Logi Go3 sisse",
                "player.skipIntro": "Jäta sissejuhatus vahele",
                "player.nextEpisode": "Järgmine osa",
                "pin.title": "Sisesta PIN-kood"
            ]
        default: // lv
            return [
                "common.ok": "Labi",
                "common.cancel": "Atcelt",
                "common.retry": "Mēģināt vēlreiz",
                "common.back": "Atpakaļ",
                "common.loading": "Ielādē...",
                "auth.qr.title": "Pieslēgties Go3",
                "auth.qr.subtitle": "Noskenē QR kodu ar tālruni vai ievadi 6 ciparu kodu Go3 lietotnē",
                "auth.password": "Pieslēgties ar e-pastu un paroli",
                "auth.msisdn": "Pieslēgties ar tālruņa numuru",
                "player.skipIntro": "Izlaist ievadu",
                "player.skipRecap": "Izlaist kopsavilkumu",
                "player.nextEpisode": "Nākamā sērija",
                "player.catchupUnavailable": "Šim raidījumam arhīvs nav pieejams",
                "stream.limit.title": "Sasniegts ierīču limits",
                "stream.limit.message": "Vienlaikus aktīvu straumju skaits ir pārsniegts. Pārtrauc skatīšanos citā ierīcē un mēģini vēlreiz.",
                "pin.title": "Ievadi 4 ciparu PIN kodu"
            ]
        }
    }
}
