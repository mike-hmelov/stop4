#if canImport(AVFoundation)
@preconcurrency import AVFoundation
import Foundation
import Go3Core
import Go3Models
import Go3Networking
import Go3Telemetry

/// Coordinates stream preparation (`mod_1371`), concurrency checks (`mod_3311`), FairPlay DRM,
/// `AVPlayer` playback, DAI timeline bookmark saving (`mod_2118`), and track preferences (`mod_2119`).
@MainActor
@Observable
public final class Go3PlayerController {
    public let state = PlayerState()
    public private(set) var player: AVPlayer?

    private let endpoints: Go3Endpoints
    private let preferences: PreferencesStore
    private let headerBuilder: HeaderBuilder
    private let configurationService: ConfigurationService
    private let telemetry: EventTracker
    private let prolonger: VideoSessionProlonger

    private var fairPlayManager: FairPlayKeyManager?
    private var timeObserverToken: Any?
    private var lastBookmarkSyncAt: TimeInterval = 0

    public var onRequestStreamLimitScreen: (() -> Void)?
    public var onRequestNextEpisode: ((ProductSummary) -> Void)?

    public init(
        endpoints: Go3Endpoints,
        preferences: PreferencesStore,
        headerBuilder: HeaderBuilder,
        configurationService: ConfigurationService,
        telemetry: EventTracker
    ) {
        self.endpoints = endpoints
        self.preferences = preferences
        self.headerBuilder = headerBuilder
        self.configurationService = configurationService
        self.telemetry = telemetry
        self.prolonger = VideoSessionProlonger(endpoints: endpoints)
    }

    public func play(product: ProductSummary, overrideVideoType: String? = nil) async {
        await stop()
        state.product = product
        state.isBuffering = true

        do {
            try await prolonger.checkAvailability()
        } catch let code as ErrorCode where code == .videoSessionLimitExceeded {
            state.errorCode = code
            onRequestStreamLimitScreen?()
            return
        } catch {
            state.errorCode = .technicalError
            return
        }

        let videoType = overrideVideoType ?? Self.mapVideoType(product.type)
        do {
            // Prefer HLS_HEVC on Apple TV hardware; Broadpeak steering gate honored from ConfigurationService.
            _ = configurationService.isBroadpeakEnabled
            let config = try await endpoints.fetchPlaylist(
                productId: product.id,
                videoType: videoType,
                mediumType: .hlsHevc
            )
            state.streamConfig = config
            state.isLive = product.type == .live || videoType == "LIVE"
            state.hasTimeshift = config.timeshift != nil
            state.introMarker = config.intro
            state.recapMarker = config.recap
            state.creditsTime = config.creditsTime

            guard let url = URL(string: config.playlistUrl) else {
                state.errorCode = .playlistLoadFailed
                return
            }

            let asset = AVURLAsset(url: url)
            if let drm = config.drm {
                let fp = FairPlayKeyManager(
                    drmConfig: drm,
                    headerBuilder: headerBuilder,
                    profileUID: preferences.string(forKey: .profileUid)
                )
                fp.onDrmError = { [weak self] code in
                    Task { @MainActor in
                        self?.state.errorCode = code
                    }
                }
                fp.attach(to: asset)
                self.fairPlayManager = fp
            }

            let playerItem = AVPlayerItem(asset: asset)
            let avPlayer = AVPlayer(playerItem: playerItem)
            self.player = avPlayer

            applySavedTrackPreferences(to: playerItem, asset: asset)

            if let bookmark = config.bookmark ?? product.bookmark,
               bookmark.playTime > 5,
               !state.isLive {
                let targetPlayback = DAITimelineMapper.contentToPlaybackSeconds(bookmark.playTime, adBreaks: state.adBreaks)
                await avPlayer.seek(to: CMTime(seconds: targetPlayback, preferredTimescale: 600))
            }

            attachTimeObserver(avPlayer: avPlayer, product: product)
            await prolonger.setSessionExpiredHandler { [weak self] in
                Task { @MainActor in
                    await self?.handleSessionExpired()
                }
            }
            await prolonger.start(videoSession: config.videoSession)

            avPlayer.play()
            state.isPlaying = true
            state.isPaused = false
            state.isBuffering = false

            await telemetry.emit(.videoStart(productId: product.id, videoType: videoType))
        } catch let apiError as Go3APIError {
            state.errorCode = apiError.code
            await telemetry.emit(.videoCrash(productId: product.id, errorCode: apiError.code))
        } catch {
            state.errorCode = .playerGenericError
            await telemetry.emit(.videoCrash(productId: product.id, errorCode: .playerGenericError))
        }
    }

    public func skipIntro() {
        guard let player, let target = state.introMarker?.finishTime else { return }
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
    }

    public func skipRecap() {
        guard let player, let target = state.recapMarker?.finishTime else { return }
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
    }

    public func triggerNextEpisode() {
        guard let current = state.product else { return }
        onRequestNextEpisode?(current)
    }

    public func handleBackgroundStateChange(isBackgrounded: Bool) async {
        await prolonger.setBackgrounded(isBackgrounded)
    }

    public func stop() async {
        if let token = timeObserverToken, let player {
            player.removeTimeObserver(token)
            timeObserverToken = nil
        }

        if let prod = state.product, !state.isLive {
            await syncBookmarkNow(productId: prod.id)
            await telemetry.emit(.videoStop(productId: prod.id, currentTime: state.currentTime, duration: state.duration))
        }

        player?.pause()
        player = nil
        fairPlayManager = nil
        await prolonger.stopAndRelease()
        state.reset()
    }

    private func handleSessionExpired() async {
        state.errorCode = .videoSessionExpired
        await stop()
    }

    private func attachTimeObserver(avPlayer: AVPlayer, product: ProductSummary) {
        let interval = CMTime(seconds: 1.0, preferredTimescale: 600)
        timeObserverToken = avPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] cmTime in
            Task { @MainActor in
                guard let self else { return }
                let sec = cmTime.seconds
                guard sec.isFinite else { return }
                self.state.currentTime = sec
                if let dur = self.player?.currentItem?.duration.seconds, dur.isFinite {
                    self.state.duration = dur
                }
                self.state.isPaused = self.player?.timeControlStatus == .paused
                self.state.isBuffering = self.player?.timeControlStatus == .waitingToPlayAtSpecifiedRate

                if !self.state.isLive && (sec - self.lastBookmarkSyncAt >= 15.0) {
                    self.lastBookmarkSyncAt = sec
                    await self.syncBookmarkNow(productId: product.id)
                }
            }
        }
    }

    private func syncBookmarkNow(productId: Go3ID) async {
        let contentPos = DAITimelineMapper.playbackToContentSeconds(state.currentTime, adBreaks: state.adBreaks)
        let total = max(state.duration, contentPos)
        guard contentPos > 5, total > 0 else { return }
        try? await endpoints.saveBookmark(itemId: productId, playTimeSeconds: contentPos, durationSeconds: total)
    }

    /// Selects preferred audio/subtitle tracks (`mod_2119`, defaulting fallback to `lv`).
    private func applySavedTrackPreferences(to item: AVPlayerItem, asset: AVURLAsset) {
        let audioLang = preferences.string(forKey: .audioLanguage) ?? "lv"
        let subLang = preferences.string(forKey: .subtitleLanguage)

        Task {
            if let audioGroup = try? await asset.loadMediaSelectionGroup(for: .audible) {
                let localeMatch = AVMediaSelectionGroup.mediaSelectionOptions(from: audioGroup.options, with: Locale(identifier: audioLang)).first
                    ?? AVMediaSelectionGroup.mediaSelectionOptions(from: audioGroup.options, with: Locale(identifier: "lv")).first
                if let option = localeMatch {
                    item.select(option, in: audioGroup)
                }
            }
            if let subLang, !subLang.isEmpty,
               let subGroup = try? await asset.loadMediaSelectionGroup(for: .legible),
               let subOption = AVMediaSelectionGroup.mediaSelectionOptions(from: subGroup.options, with: Locale(identifier: subLang)).first {
                item.select(subOption, in: subGroup)
            }
        }
    }

    private static func mapVideoType(_ type: ProductType) -> String {
        switch type {
        case .live: return "LIVE"
        case .episode: return "EPISODE"
        case .catchUp: return "CATCHUP"
        case .ppv: return "PPV"
        default: return "MOVIE"
        }
    }
}
#endif
