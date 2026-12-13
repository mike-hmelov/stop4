#if canImport(SwiftUI) && canImport(UIKit) && canImport(AuthenticationServices) && canImport(CoreImage)
import AuthenticationServices
import CoreImage
import CoreImage.CIFilterBuiltins
import Go3Core
import Go3Models
import SwiftUI
import UIKit

/// Native tvOS Sign-In Flow: Primary QR/OTC device pairing + Email/Password + MSISDN OTP + Sign in with Apple.
/// Avoids any browser or WebView bridges since tvOS runs natively.
public struct LoginRootView: View {
    @Bindable var authService: AuthService
    let i18n: I18nService
    let onDismiss: (() -> Void)?

    @State private var showPasswordSheet = false
    @State private var showMsisdnSheet = false

    public init(authService: AuthService, i18n: I18nService, onDismiss: (() -> Void)? = nil) {
        self.authService = authService
        self.i18n = i18n
        self.onDismiss = onDismiss
    }

    public var body: some View {
        HStack(spacing: 80) {
            VStack(alignment: .leading, spacing: 24) {
                Text(i18n.translate("auth.qr.title"))
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)

                Text(i18n.translate("auth.qr.subtitle"))
                    .font(.title3)
                    .foregroundStyle(Go3Theme.textSecondary)
                    .frame(maxWidth: 540, alignment: .leading)

                if let pairing = authService.pairingSession {
                    HStack(spacing: 36) {
                        QRCodeImageView(content: pairing.verificationUrl)
                            .frame(width: 240, height: 240)
                            .padding(16)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16))

                        VStack(alignment: .leading, spacing: 10) {
                            Text("OTC")
                                .font(.headline)
                                .foregroundStyle(Go3Theme.textSecondary)
                            Text(pairing.code)
                                .font(.system(size: 56, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(.top, 12)
                } else {
                    ProgressView()
                        .tint(.white)
                }

                if let err = authService.errorMessage {
                    Text(err)
                        .font(.callout)
                        .foregroundStyle(Go3Theme.accentPrimary)
                }
            }

            VStack(spacing: 20) {
                Button(i18n.translate("auth.password")) {
                    showPasswordSheet = true
                }
                .buttonStyle(.borderedProminent)
                .tint(Go3Theme.accentPrimary)
                .frame(width: 420)

                Button(i18n.translate("auth.msisdn")) {
                    showMsisdnSheet = true
                }
                .buttonStyle(.bordered)
                .frame(width: 420)

                SignInWithAppleButton(.signIn) { request in
                    request.requestedScopes = [.email, .fullName]
                } onCompletion: { result in
                    guard case .success(let auth) = result,
                          let cred = auth.credential as? ASAuthorizationAppleIDCredential,
                          let idTokenData = cred.identityToken,
                          let idToken = String(data: idTokenData, encoding: .utf8) else {
                        return
                    }
                    let authCode = cred.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
                    Task {
                        await authService.loginWithApple(identityToken: idToken, authorizationCode: authCode)
                    }
                }
                .frame(width: 420, height: 64)

                if let onDismiss {
                    Button(i18n.translate("common.cancel")) {
                        onDismiss()
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(80)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Go3Theme.backgroundPrimary.ignoresSafeArea())
        .task {
            await authService.startTvPairingFlow()
        }
        .onDisappear {
            authService.stopTvPairingPoll()
        }
        .sheet(isPresented: $showPasswordSheet) {
            PasswordLoginView(authService: authService, i18n: i18n)
        }
        .sheet(isPresented: $showMsisdnSheet) {
            MsisdnLoginView(authService: authService, i18n: i18n)
        }
    }
}

public struct QRCodeImageView: View {
    public let content: String

    public init(content: String) {
        self.content = content
    }

    public var body: some View {
        if let image = generateQR(from: content) {
            Image(uiImage: image)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
        } else {
            Image(systemName: "qrcode")
                .resizable()
                .scaledToFit()
                .foregroundStyle(.black)
        }
    }

    private func generateQR(from string: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        guard let output = filter.outputImage,
              let cgImage = context.createCGImage(output, from: output.extent) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}

public struct PasswordLoginView: View {
    @Bindable var authService: AuthService
    let i18n: I18nService
    @Environment(\.dismiss) private var dismiss

    @State private var email = ""
    @State private var password = ""

    public var body: some View {
        VStack(spacing: 28) {
            Text(i18n.translate("auth.password"))
                .font(.title2.bold())

            TextField("E-mail", text: $email)
                .textContentType(.username)
                .autocorrectionDisabled()
                .frame(width: 520)

            SecureField("Password", text: $password)
                .textContentType(.password)
                .frame(width: 520)

            HStack(spacing: 24) {
                Button(i18n.translate("common.cancel")) { dismiss() }
                Button(i18n.translate("common.ok")) {
                    Task {
                        await authService.loginWithPassword(login: email, password: password)
                        if authService.isAuthenticated {
                            dismiss()
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(email.isEmpty || password.isEmpty || authService.isLoading)
            }
        }
        .padding(60)
    }
}

public struct MsisdnLoginView: View {
    @Bindable var authService: AuthService
    let i18n: I18nService
    @Environment(\.dismiss) private var dismiss

    @State private var phone = "+371"
    @State private var code = ""
    @State private var sessionUuid: String?

    public var body: some View {
        VStack(spacing: 28) {
            Text(i18n.translate("auth.msisdn"))
                .font(.title2.bold())

            if let uuid = sessionUuid {
                TextField("OTP Code", text: $code)
                    .frame(width: 420)
                Button(i18n.translate("common.ok")) {
                    Task {
                        await authService.verifyMsisdnCode(code: code, uuid: uuid)
                        if authService.isAuthenticated { dismiss() }
                    }
                }
                .buttonStyle(.borderedProminent)
            } else {
                TextField("+371...", text: $phone)
                    .frame(width: 420)
                Button("Send SMS Code") {
                    Task {
                        sessionUuid = try? await authService.requestMsisdnCode(phoneNumber: phone)
                    }
                }
                .buttonStyle(.borderedProminent)
            }

            Button(i18n.translate("common.cancel")) { dismiss() }
        }
        .padding(60)
    }
}

public struct ProfilePickerView: View {
    @Bindable var profileService: ProfileService
    let onSelected: () -> Void

    public init(profileService: ProfileService, onSelected: @escaping () -> Void) {
        self.profileService = profileService
        self.onSelected = onSelected
    }

    public var body: some View {
        VStack(spacing: 48) {
            Text("Who is watching?")
                .font(.largeTitle.bold())
                .foregroundStyle(.white)

            HStack(spacing: 40) {
                ForEach(profileService.profiles) { profile in
                    Button {
                        Task {
                            await profileService.selectProfile(profile)
                            onSelected()
                        }
                    } label: {
                        VStack(spacing: 16) {
                            Circle()
                                .fill(profile.kids ? Go3Theme.accentKids : Go3Theme.accentPrimary)
                                .frame(width: 180, height: 180)
                                .overlay {
                                    Text(String(profile.nickname.prefix(1)).uppercased())
                                        .font(.system(size: 64, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            Text(profile.nickname)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(.white)
                        }
                    }
                    .buttonStyle(.card)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Go3Theme.backgroundPrimary.ignoresSafeArea())
    }
}

public struct AdultPinView: View {
    @Bindable var pinService: AdultPinService
    let i18n: I18nService
    let onVerified: () -> Void
    let onCancel: () -> Void

    @State private var digits: String = ""

    public init(pinService: AdultPinService, i18n: I18nService, onVerified: @escaping () -> Void, onCancel: @escaping () -> Void) {
        self.pinService = pinService
        self.i18n = i18n
        self.onVerified = onVerified
        self.onCancel = onCancel
    }

    public var body: some View {
        VStack(spacing: 32) {
            Text(i18n.translate("pin.title"))
                .font(.title.bold())
                .foregroundStyle(.white)

            HStack(spacing: 20) {
                ForEach(0..<4, id: \.self) { idx in
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.white.opacity(0.6), lineWidth: 2)
                        .frame(width: 68, height: 82)
                        .overlay {
                            if idx < digits.count {
                                Circle().fill(Color.white).frame(width: 18, height: 18)
                            }
                        }
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.fixed(96), spacing: 16), count: 5), spacing: 16) {
                ForEach(0..<10, id: \.self) { num in
                    Button("\(num)") {
                        guard digits.count < 4 else { return }
                        digits.append("\(num)")
                        if digits.count == 4 {
                            Task {
                                if await pinService.verify(pin: digits) {
                                    onVerified()
                                } else {
                                    digits = ""
                                }
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                }
            }

            if let err = pinService.errorMessage {
                Text(err).foregroundStyle(Go3Theme.accentPrimary)
            }

            Button(i18n.translate("common.cancel")) {
                onCancel()
            }
            .buttonStyle(.plain)
        }
        .padding(60)
        .background(Go3Theme.backgroundElevated.clipShape(RoundedRectangle(cornerRadius: 24)))
    }
}
#endif
