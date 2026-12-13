import Go3Auth
import Go3Core
import Go3Features
import Go3Models
import Go3Player
import SwiftUI

#if canImport(UIKit)
@main
struct Go3TVApp: App {
    @State private var container = DependencyContainer()
    @State private var showPlayer = false
    @State private var showLoginModal = false
    @State private var showProfilePicker = false
    @State private var pendingAdultPlayProduct: ProductSummary?
    @State private var showProfilingSheet = false

    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            rootContent
                .task {
                    container.playerController.onRequestStreamLimitScreen = {
                        container.router.push(.streamLimit)
                        showPlayer = false
                    }
                    await container.bootstrap()
                    if container.authService.isAuthenticated,
                       container.profileService.shouldPromptProfilePickerOnLaunch {
                        showProfilePicker = true
                    } else {
                        evaluateProfilingPrompt()
                    }
                }
                .onOpenURL { url in
                    container.router.handleUniversalLink(url, needsProfilePicker: showProfilePicker)
                }
                .onChange(of: scenePhase) { _, phase in
                    Task {
                        await container.playerController.handleBackgroundStateChange(isBackgrounded: phase != .active)
                    }
                }
        }
    }

    @ViewBuilder
    private var rootContent: some View {
        ZStack(alignment: .bottom) {
            if !container.isInitialized {
                VStack(spacing: 24) {
                    ProgressView()
                        .tint(.white)
                    Text("Go3")
                        .font(.largeTitle.bold())
                        .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Go3Theme.backgroundPrimary.ignoresSafeArea())
            } else {
                mainTabView
            }

            if let toast = container.activeToastMessage {
                Text(toast)
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(Color.black.opacity(0.85))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                    .padding(.bottom, 40)
            }
        }
        .fullScreenCover(isPresented: $showPlayer) {
            Go3PlayerView(controller: container.playerController, i18n: container.i18nService) {
                showPlayer = false
            }
        }
        .fullScreenCover(isPresented: $showLoginModal) {
            LoginRootView(authService: container.authService, i18n: container.i18nService) {
                showLoginModal = false
            }
        }
        .fullScreenCover(isPresented: $showProfilePicker) {
            ProfilePickerView(profileService: container.profileService) {
                showProfilePicker = false
                container.router.flushPendingDeepLink()
                evaluateProfilingPrompt()
            }
        }
        .sheet(item: $pendingAdultPlayProduct) { product in
            AdultPinView(
                pinService: container.adultPinService,
                i18n: container.i18nService,
                onVerified: {
                    pendingAdultPlayProduct = nil
                    launchPlayback(product)
                },
                onCancel: {
                    pendingAdultPlayProduct = nil
                }
            )
        }
        .sheet(isPresented: $showProfilingSheet) {
            ProfilingPromptView(container: container) {
                showProfilingSheet = false
            }
        }
    }

    private var mainTabView: some View {
        let tabs = container.menuDocument.effectiveTabs(isKids: container.profileService.isKidsMode)
        return NavigationStack(path: Bindable(container.router).navigationPath) {
            TabView(selection: Bindable(container.router).selectedTabName) {
                ForEach(tabs) { item in
                    tabDestination(for: item)
                        .tabItem {
                            Text(item.title ?? item.name)
                        }
                        .tag(item.name)
                }

                SettingsView(
                    authService: container.authService,
                    profileService: container.profileService,
                    i18n: container.i18nService,
                    cmpService: container.cmpService,
                    endpoints: container.endpoints,
                    telemetry: container.telemetry,
                    environment: container.environment,
                    onSwitchProfile: { showProfilePicker = true },
                    onOpenLogin: { showLoginModal = true }
                )
                .tabItem {
                    Text("Settings")
                }
                .tag("SETTINGS")
            }
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .detail(let id, let type):
                    let stub = ProductSummary(id: id, type: type ?? .vod, title: "Loading...")
                    DetailView(
                        product: stub,
                        endpoints: container.endpoints,
                        playerController: container.playerController,
                        profileService: container.profileService,
                        telemetry: container.telemetry,
                        onPlayRequested: { product in requestPlayback(product) },
                        onSelectRelated: { rel in container.router.push(.detail(id: rel.id, type: rel.type)) }
                    )
                case .catalog(let categoryId, let title):
                    CatalogView(
                        endpoints: container.endpoints,
                        categoryId: categoryId,
                        title: title,
                        isKidsMode: container.profileService.isKidsMode
                    ) { product in
                        container.router.push(.detail(id: product.id, type: product.type))
                    }
                case .liveTV(_):
                    LiveTVView(
                        liveManager: container.liveManager,
                        timeService: container.timeService,
                        telemetry: container.telemetry,
                        isKidsMode: container.profileService.isKidsMode
                    ) { channel, _ in
                        let summary = ProductSummary(id: channel.id, type: .live, title: channel.title, paid: channel.paid)
                        requestPlayback(summary)
                    }
                case .streamLimit:
                    VStack(spacing: 24) {
                        Text(container.i18nService.translate("stream.limit.title"))
                            .font(.largeTitle.bold())
                        Text(container.i18nService.translate("stream.limit.message"))
                            .foregroundStyle(Go3Theme.textSecondary)
                        Button(container.i18nService.translate("common.back")) {
                            container.router.navigationPath.removeAll()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                case .profiles:
                    ProfilePickerView(profileService: container.profileService) {
                        container.router.navigationPath.removeAll()
                    }
                case .settings:
                    SettingsView(
                        authService: container.authService,
                        profileService: container.profileService,
                        i18n: container.i18nService,
                        cmpService: container.cmpService,
                        endpoints: container.endpoints,
                        telemetry: container.telemetry,
                        environment: container.environment,
                        onSwitchProfile: { showProfilePicker = true },
                        onOpenLogin: { showLoginModal = true }
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func tabDestination(for item: MenuItem) -> some View {
        switch item.name.uppercased() {
        case "LIVE_TV":
            LiveTVView(
                liveManager: container.liveManager,
                timeService: container.timeService,
                telemetry: container.telemetry,
                isKidsMode: container.profileService.isKidsMode
            ) { channel, _ in
                let summary = ProductSummary(id: channel.id, type: .live, title: channel.title, paid: channel.paid)
                requestPlayback(summary)
            }
        case "CATALOG":
            CatalogView(
                endpoints: container.endpoints,
                isKidsMode: container.profileService.isKidsMode
            ) { product in
                container.router.push(.detail(id: product.id, type: product.type))
            }
        case "SEARCH":
            SearchView(
                endpoints: container.endpoints,
                preferences: container.preferences,
                telemetry: container.telemetry,
                isKidsMode: container.profileService.isKidsMode
            ) { product in
                container.router.push(.detail(id: product.id, type: product.type))
            }
        case "MY_LIST", "BOOKMARKS", "FAVOURITES":
            MyListView(
                endpoints: container.endpoints,
                isKidsMode: container.profileService.isKidsMode
            ) { product in
                container.router.push(.detail(id: product.id, type: product.type))
            }
        default:
            HomeSectionsView(
                endpoints: container.endpoints,
                isKidsMode: container.profileService.isKidsMode,
                telemetry: container.telemetry
            ) { product in
                container.router.push(.detail(id: product.id, type: product.type))
            }
        }
    }

    private func requestPlayback(_ product: ProductSummary) {
        if container.environment.features.isAgeConfirmEnabled,
           let ratingStr = product.ageRating,
           let rating = Int(ratingStr),
           let maxAllowed = container.profileService.activeProfile?.maxRating,
           rating > maxAllowed {
            pendingAdultPlayProduct = product
            return
        }
        launchPlayback(product)
    }

    private func launchPlayback(_ product: ProductSummary) {
        showPlayer = true
        Task {
            await container.playerController.play(product: product)
        }
    }

    private func evaluateProfilingPrompt() {
        if ProfilingGate.isProfilingRequired(
            subscriber: container.authService.subscriber,
            isKidsProfile: container.profileService.isKidsMode
        ), ProfilingGate.hasCooldownExpired(
            preferences: container.preferences,
            thresholdSeconds: container.configurationService.profilingThresholdSeconds
        ) {
            ProfilingGate.markShown(preferences: container.preferences)
            showProfilingSheet = true
        }
    }
}

private struct ProfilingPromptView: View {
    let container: DependencyContainer
    let onDone: () -> Void

    @State private var dob = "1990-01-01"
    @State private var gender = "MALE"

    var body: some View {
        VStack(spacing: 28) {
            Text("Complete Your Profile")
                .font(.title.bold())
            TextField("YYYY-MM-DD", text: $dob).frame(width: 420)
            Picker("Gender", selection: $gender) {
                Text("Male").tag("MALE")
                Text("Female").tag("FEMALE")
            }
            .pickerStyle(.segmented)
            .frame(width: 420)

            HStack(spacing: 24) {
                Button("Skip") { onDone() }
                Button("Save") {
                    Task {
                        try? await container.endpoints.updateProfiling(dob: dob, gender: gender)
                        onDone()
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(60)
    }
}
#endif
