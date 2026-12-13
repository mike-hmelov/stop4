# Go3 Latvia — Native Apple TV (tvOS 18+) Reimplementation

This workspace contains the modular Swift 6 reimplementation of Go3 Latvia (`lv.tv3.go3`) for **Apple TV (tvOS 18+)** derived from the functional and architectural documentation in [../docs/README.md](../docs/README.md).

## Architecture Overview

| Package / Target | Responsibility |
| :--- | :--- |
| `Go3Core` | `OM_LV` environment, Keychain & UserDefaults storage, `https://go3.lv` cookie jar, i18n (`/translation`), server clock sync (`/time`), remote `CONFIGURATION`, tvOS dark/kids theme |
| `Go3Models` | `Sendable` `Codable` domain DTOs (`Vod`, `Serial`, `Season`, `Episode`, `Channel`, `Program`, `BundleProduct`, `Order`, `Profile`, `Bookmark`, `StreamConfig`) and full `ErrorCode` catalog |
| `Go3Networking` | `URLSession` client with `API-*` headers, `tenant`/`lang` query injection, and `SessionActor` (dual `jwt` single-flight `/api/refresh` + legacy `fo-token` `httpsession` keepalive) |
| `Go3EPG` | `LiveManagerActor` (hour-rounded 6-day EPG window cache, chunked fetching, gap synthesis, 30s ticker) + UIKit 2D `UICollectionView` EPG timeline grid |
| `Go3Player` | `AVPlayerViewController`, FairPlay Streaming (`AVContentKeySession`), `HLS`/`HLS_HEVC`, DAI `playbackToContentMs`/`contentToPlaybackMs`, `/prolongUrl` keepalive, Skip Intro/Recap/Up-Next, native PiP |
| `Go3Auth` | QR + 6-digit OTC TV device pairing (`/devices/otc`), Password login, MSISDN OTP, Sign in with Apple (`AuthenticationServices`), multi-profile + Kids mode, 4-digit Adult PIN, profiling cooldown, TCF v2 CMP |
| `Go3Telemetry` | Unified `EventTracker`, `ApplicationMonitor`, `BitrateMonitor`, Sentry remote-filtered `beforeSend`, NPAW/Youbora, Braze, and iPresso REST adapters |
| `Go3Features` | Dynamic remote-menu `AppRouter` + `https://go3.lv` Universal Link parser, Home Sections, Catalog, Detail, Live TV, Siri Search, My List, and Settings/Diagnostics |
| `App` & `TopShelf` | `Go3TV` `@main` SwiftUI app container, `DependencyContainer`, and `TVTopShelfContentProvider` extension |

## Running Builds & Tests on Linux (Swift 6.4.3)

Swift 6.4.3 is installed in `~/.local/share/swiftly/bin` (`swiftly`) to compile all 8 Swift Packages (core/networking/EPG/player logic/auth services/telemetry/routing) and execute all 6 `XCTest` suites natively on Linux. Apple-only UI/media frameworks (`SwiftUI`, `UIKit`, `AVKit`, `AVFoundation`, `TVServices`) are conditionally guarded with `#if canImport(...)` so package logic builds cleanly on Linux while remaining active on tvOS.

```bash
export PATH="$HOME/.local/share/swiftly/bin:$PATH"
for pkg in Go3Core Go3Models Go3Networking Go3EPG Go3Player Go3Features; do
  (cd tvos/Packages/$pkg && swift test)
done
for pkg in Go3Telemetry Go3Auth; do
  (cd tvos/Packages/$pkg && swift build)
done
```

## GitHub Actions CI (Automated Device `.ipa` & Simulator `.app` Packaging)

A GitHub Actions workflow is included at [`.github/workflows/build-tvos-ipa.yml`](.github/workflows/build-tvos-ipa.yml) running on `macos-15`. Every run publishes the **`Go3TV-tvOS-Bundles`** artifact containing **both**:
- Physical Apple TV device package (`Go3TV-unsigned.ipa` or signed `Go3TV.ipa`)
- Apple TV Simulator app bundle (`Go3TV-tvOS-Simulator.app.zip` — unzip on macOS and drag `Go3TV.app` onto the Apple TV Simulator or install via `xcrun simctl install booted Go3TV.app`)

- **Unsigned mode (zero configuration)**: Push directly to GitHub to run tvOS unit tests, `xcodegen generate`, archive the device `.ipa`, and build the Simulator `.app.zip`.
- **Signed mode (`.ipa` for device or App Store Connect)**: Configure these 5 repository secrets in GitHub Settings (`Settings -> Secrets and variables -> Actions`):
  - `APPLE_CERTIFICATE_BASE64` — base64-encoded Apple Distribution/Development `.p12`
  - `APPLE_CERTIFICATE_PASSWORD` — `.p12` export password
  - `APPLE_PROVISIONING_PROFILE_APP_BASE64` — base64-encoded `.mobileprovision` for `lv.tv3.go3.tvos`
  - `APPLE_PROVISIONING_PROFILE_TOPSHELF_BASE64` — base64-encoded `.mobileprovision` for `lv.tv3.go3.tvos.topshelf`
  - `APPLE_TEAM_ID` — 10-character Apple Developer Team ID

```bash
cd tvos
git push -u origin master
```

## Building & Testing on macOS (Xcode 16+)

> **Note**: Apple's tvOS 18 SDK (`SwiftUI`, `UIKit`, `AVKit`, FairPlay `AVContentKeySession`, `TVServices`), XcodeGen project compilation, and Apple TV Simulator runtime require macOS + Xcode 16+.

1. Install [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`) and Xcode 16+ with the tvOS 18 SDK.
2. Generate the Xcode project:
   ```bash
   cd tvos
   xcodegen generate
   open Go3TV.xcodeproj
   ```
3. **Provisioning & Vendor SDKs**:
   - Configure Signing & Capabilities for `Go3TV` and `Go3TopShelf` (`group.lv.tv3.go3.tvos`, `applinks:go3.lv`, Sign in with Apple).
   - Provide your environment keys in `App/Info.plist` / build configuration (`SENTRY_DSN`, `BRAZE_API_KEY`, `NPAW_ACCOUNT_CODE`, etc. — kept `<REDACTED>` in repository templates).
   - Wire production vendor SPM packages into `Packages/Go3Telemetry/Package.swift` and `Packages/Go3Player/Package.swift` (`sentry-cocoa`, `braze-swift-sdk`, NPAW tvOS plugin, Broadpeak `SmartLib`, Google IMA tvOS SDK).
   - Confirm with Go3 backend engineering the tvOS `API-DeviceInfo` string and FairPlay FPS certificate (`certificateUrl`) / CKC endpoint payload formatting for `FairPlayKeyManager`.
4. Run unit tests per SPM package on macOS (`xcodebuild test -scheme <PackageName> -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation)'`):
   - `Go3Core`, `Go3Models`, `Go3Networking`, `Go3EPG`, `Go3Player`, `Go3Features`
