import Foundation
import Go3Models

/// Bidirectional stitched-ad timeline mapper faithfully ported from `mod_2118`.
public enum DAITimelineMapper {
    /// Converts stitched playback position (including ads) to content-only position in milliseconds.
    public static func playbackToContentMs(_ playbackMs: Int64, adBreaks: [AdBreak]) -> Int64 {
        guard !adBreaks.isEmpty else { return playbackMs }
        var accumulatedAdMs: Int64 = 0

        for adBreak in adBreaks {
            let breakEnd = adBreak.startMs + adBreak.durationMs
            if playbackMs >= breakEnd {
                accumulatedAdMs += adBreak.durationMs
            } else if playbackMs >= adBreak.startMs {
                return adBreak.startMs - accumulatedAdMs
            } else {
                break
            }
        }
        return playbackMs - accumulatedAdMs
    }

    /// Converts content-only position in milliseconds to stitched playback timeline position.
    public static func contentToPlaybackMs(_ contentMs: Int64, adBreaks: [AdBreak]) -> Int64 {
        guard !adBreaks.isEmpty else { return contentMs }
        var accumulatedAdMs: Int64 = 0

        for adBreak in adBreaks {
            let contentStart = adBreak.startMs - accumulatedAdMs
            if contentMs >= contentStart {
                accumulatedAdMs += adBreak.durationMs
            } else {
                break
            }
        }
        return contentMs + accumulatedAdMs
    }

    public static func playbackToContentSeconds(_ playbackSeconds: TimeInterval, adBreaks: [AdBreak]) -> TimeInterval {
        let ms = Int64((playbackSeconds * 1000.0).rounded())
        return TimeInterval(playbackToContentMs(ms, adBreaks: adBreaks)) / 1000.0
    }

    public static func contentToPlaybackSeconds(_ contentSeconds: TimeInterval, adBreaks: [AdBreak]) -> TimeInterval {
        let ms = Int64((contentSeconds * 1000.0).rounded())
        return TimeInterval(contentToPlaybackMs(ms, adBreaks: adBreaks)) / 1000.0
    }
}
