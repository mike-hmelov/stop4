import Foundation
import Go3Models
import Observation

/// Observable playback state mirroring `PlayerContext` (`mod_1721`).
@MainActor
@Observable
public final class PlayerState {
    public var product: ProductSummary?
    public var streamConfig: StreamConfig?
    public var isPlaying: Bool = false
    public var isPaused: Bool = false
    public var isBuffering: Bool = true
    public var isLive: Bool = false
    public var hasTimeshift: Bool = false
    public var isCatchupUnavailable: Bool = false
    public var isPiPActive: Bool = false

    public var currentTime: TimeInterval = 0
    public var duration: TimeInterval = 0
    public var adBreaks: [AdBreak] = []
    public var isAdPlaying: Bool = false

    public var introMarker: IntroRecapMarker?
    public var recapMarker: IntroRecapMarker?
    public var creditsTime: TimeInterval?

    public var errorCode: ErrorCode?

    public init() {}

    public var isSkipIntroVisible: Bool {
        guard let intro = introMarker else { return false }
        return currentTime >= intro.startTime && currentTime < intro.finishTime && !isAdPlaying
    }

    public var isSkipRecapVisible: Bool {
        guard let recap = recapMarker else { return false }
        return currentTime >= recap.startTime && currentTime < recap.finishTime && !isAdPlaying
    }

    public var isNextEpisodeVisible: Bool {
        guard let credits = creditsTime, credits > 0 else { return false }
        return currentTime >= credits && !isLive && !isAdPlaying
    }

    public func reset() {
        product = nil
        streamConfig = nil
        isPlaying = false
        isPaused = false
        isBuffering = true
        isLive = false
        hasTimeshift = false
        isCatchupUnavailable = false
        isPiPActive = false
        currentTime = 0
        duration = 0
        adBreaks = []
        isAdPlaying = false
        introMarker = nil
        recapMarker = nil
        creditsTime = nil
        errorCode = nil
    }
}
