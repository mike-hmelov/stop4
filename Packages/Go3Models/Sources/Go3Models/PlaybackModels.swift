import Foundation

public struct DrmConfig: Codable, Hashable, Sendable {
    public let licenseUrl: String
    public let certificateUrl: String?
    public let persistent: Bool?
    public let hdcpLevel: String?
    public let multiKey: Bool?

    public init(
        licenseUrl: String,
        certificateUrl: String? = nil,
        persistent: Bool? = nil,
        hdcpLevel: String? = nil,
        multiKey: Bool? = nil
    ) {
        self.licenseUrl = licenseUrl
        self.certificateUrl = certificateUrl
        self.persistent = persistent
        self.hdcpLevel = hdcpLevel
        self.multiKey = multiKey
    }
}

public struct VideoSession: Codable, Hashable, Sendable {
    public let prolongUrl: String
    public let prolongInterval: TimeInterval?

    public init(prolongUrl: String, prolongInterval: TimeInterval? = 60) {
        self.prolongUrl = prolongUrl
        self.prolongInterval = prolongInterval
    }
}

public struct TimeshiftConfig: Codable, Hashable, Sendable {
    public let dvrWindow: TimeInterval?
    public let minTimestamp: Int64?
    public let maxTimestamp: Int64?

    public init(dvrWindow: TimeInterval? = nil, minTimestamp: Int64? = nil, maxTimestamp: Int64? = nil) {
        self.dvrWindow = dvrWindow
        self.minTimestamp = minTimestamp
        self.maxTimestamp = maxTimestamp
    }
}

/// Time range marker for Skip Intro / Skip Recap overlays (`mod_1371`, `mod_1721`).
public struct IntroRecapMarker: Codable, Hashable, Sendable {
    public let startTime: TimeInterval
    public let finishTime: TimeInterval

    enum CodingKeys: String, CodingKey {
        case startTime = "introStartTime"
        case finishTime = "introFinishTime"
    }

    public init(startTime: TimeInterval, finishTime: TimeInterval) {
        self.startTime = startTime
        self.finishTime = finishTime
    }
}

/// Stitched advert break entry used by `DAITimelineMapper` (`mod_2118`).
public struct AdBreak: Codable, Hashable, Sendable {
    public let startMs: Int64
    public let durationMs: Int64

    public init(startMs: Int64, durationMs: Int64) {
        self.startMs = startMs
        self.durationMs = durationMs
    }
}

public struct SubtitleTrackInfo: Codable, Hashable, Sendable {
    public let language: String
    public let url: String
    public let format: SubtitleFormat?
    public let name: String?
}

public struct StreamConfig: Codable, Hashable, Sendable {
    public let productId: Go3ID
    public let playlistUrl: String
    public let videoType: String
    public let mediumType: MediumType
    public let videoSession: VideoSession?
    public let drm: DrmConfig?
    public let vmapUrl: String?
    public let dai: Bool?
    public let intro: IntroRecapMarker?
    public let recap: IntroRecapMarker?
    public let creditsTime: TimeInterval?
    public let nextEpisodeDelay: TimeInterval?
    public let timeshift: TimeshiftConfig?
    public let subtitles: [SubtitleTrackInfo]?
    public let bookmark: Bookmark?

    public init(
        productId: Go3ID,
        playlistUrl: String,
        videoType: String,
        mediumType: MediumType = .hls,
        videoSession: VideoSession? = nil,
        drm: DrmConfig? = nil,
        vmapUrl: String? = nil,
        dai: Bool? = nil,
        intro: IntroRecapMarker? = nil,
        recap: IntroRecapMarker? = nil,
        creditsTime: TimeInterval? = nil,
        nextEpisodeDelay: TimeInterval? = nil,
        timeshift: TimeshiftConfig? = nil,
        subtitles: [SubtitleTrackInfo]? = nil,
        bookmark: Bookmark? = nil
    ) {
        self.productId = productId
        self.playlistUrl = playlistUrl
        self.videoType = videoType
        self.mediumType = mediumType
        self.videoSession = videoSession
        self.drm = drm
        self.vmapUrl = vmapUrl
        self.dai = dai
        self.intro = intro
        self.recap = recap
        self.creditsTime = creditsTime
        self.nextEpisodeDelay = nextEpisodeDelay
        self.timeshift = timeshift
        self.subtitles = subtitles
        self.bookmark = bookmark
    }
}

public struct StreamAvailabilityResponse: Codable, Sendable {
    public let limit: Int?
    public let limitReached: Bool

    public init(limit: Int? = nil, limitReached: Bool) {
        self.limit = limit
        self.limitReached = limitReached
    }
}

public struct SpriteFrame: Codable, Hashable, Sendable {
    public let url: URL
    public let width: Double
    public let height: Double
    public let totalHeight: Double
    public let offsetTop: Double
    public let seekTime: TimeInterval
}
