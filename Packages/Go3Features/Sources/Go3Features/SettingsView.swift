#if canImport(SwiftUI)
import Go3Auth
import Go3Core
import Go3Models
import Go3Networking
import Go3Telemetry
import SwiftUI

/// tvOS Settings, Language Selection (`lv`/`en`/`ru`/`lt`/`ee`), Profile Switching, CMP Consent, and Diagnostics (`mod_3172`).
public struct SettingsView: View {
    @Bindable var authService: AuthService
    @Bindable var profileService: ProfileService
    @Bindable var i18n: I18nService
    @Bindable var cmpService: CMPService
    let endpoints: Go3Endpoints
    let telemetry: EventTracker
    let environment: Go3Environment
    let onSwitchProfile: () -> Void
    let onOpenLogin: () -> Void

    @State private var diagnosticStatus: String = "Not checked"

    public init(
        authService: AuthService,
        profileService: ProfileService,
        i18n: I18nService,
        cmpService: CMPService,
        endpoints: Go3Endpoints,
        telemetry: EventTracker,
        environment: Go3Environment,
        onSwitchProfile: @escaping () -> Void,
        onOpenLogin: @escaping () -> Void
    ) {
        self.authService = authService
        self.profileService = profileService
        self.i18n = i18n
        self.cmpService = cmpService
        self.endpoints = endpoints
        self.telemetry = telemetry
        self.environment = environment
        self.onSwitchProfile = onSwitchProfile
        self.onOpenLogin = onOpenLogin
    }

    public var body: some View {
        List {
            Section("Account") {
                if authService.isAuthenticated, let sub = authService.subscriber {
                    LabeledContent("Subscriber ID", value: sub.id.description)
                    if let email = sub.email {
                        LabeledContent("Email", value: email)
                    }
                    LabeledContent("Tier", value: sub.tier?.rawValue ?? "-")
                    Button("Switch Profile") {
                        onSwitchProfile()
                    }
                    Button("Sign Out", role: .destructive) {
                        Task { await authService.logout() }
                    }
                } else {
                    Button(i18n.translate("auth.qr.title")) {
                        onOpenLogin()
                    }
                }
            }

            Section("Language") {
                ForEach(environment.supportedLanguages, id: \.self) { lang in
                    Button {
                        Task {
                            i18n.setLanguage(lang)
                            if let remote = try? await endpoints.fetchTranslations(language: lang) {
                                i18n.applyRemoteTranslations(remote)
                            }
                            try? await endpoints.setLanguage(lang)
                            await endpoints.client.setLanguage(lang)
                            await telemetry.emit(.appLanguageChange(language: lang))
                        }
                    } label: {
                        HStack {
                            Text(lang.uppercased())
                            Spacer()
                            if i18n.currentLanguage == lang {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            }

            Section("Privacy & Consent (TCF v2)") {
                LabeledContent("Consent Status", value: cmpService.tcString ?? "Not Set")
                Button("Accept All Consent") {
                    cmpService.saveConsent(acceptedAll: true)
                }
                Button("Essential Only") {
                    cmpService.saveConsent(acceptedAll: false)
                }
            }

            Section("Diagnostics (mod_3172)") {
                LabeledContent("Environment", value: "\(environment.environmentName) (\(environment.defaultTenant))")
                LabeledContent("OS", value: ProcessInfo.processInfo.operatingSystemVersionString)
                LabeledContent("Diagnostic Probe", value: diagnosticStatus)
                Button("Run Network & Diagnostic Check") {
                    Task {
                        do {
                            let info = try await endpoints.fetchDiagnostic()
                            diagnosticStatus = info.isEmpty ? "OK" : info.map { "\($0.key)=\($0.value)" }.joined(separator: ", ")
                        } catch {
                            diagnosticStatus = "Failed: \(error)"
                        }
                    }
                }
            }
        }
        .background(Go3Theme.background(isKids: profileService.isKidsMode).ignoresSafeArea())
    }
}
#endif
