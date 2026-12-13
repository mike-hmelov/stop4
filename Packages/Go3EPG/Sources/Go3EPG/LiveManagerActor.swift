import Foundation
import Go3Core
import Go3Models
import Go3Networking

/// Faithful Swift 6 actor port of `@redge-media/sdk` `LiveManager` + `ProgramsCollection` (`mod_1386` / `mod_1299`).
public actor LiveManagerActor {
    public enum Constants {
        public static let channelsRange = 4
        public static let chunkMultiplier = 6
        public static let hoursRange = 3
        public static let maxDaySinceOffset = 6
        public static let maxDayTillOffset = 6
        public static let roundingSeconds: TimeInterval = 3600
        public static let progressUpdateIntervalSeconds: TimeInterval = 30
        public static let timeThresholdSeconds: TimeInterval = 120
        public static let programsMaxLength = 3000
    }

    public protocol DataSource: Sendable {
        func fetchChannels() async throws -> [Channel]
        func fetchPrograms(channelIds: [Go3ID], sinceISO: String, tillISO: String) async throws -> [Program]
    }

    public struct EndpointsDataSource: DataSource {
        private let endpoints: Go3Endpoints
        public init(endpoints: Go3Endpoints) {
            self.endpoints = endpoints
        }
        public func fetchChannels() async throws -> [Channel] {
            try await endpoints.fetchLiveChannels()
        }
        public func fetchPrograms(channelIds: [Go3ID], sinceISO: String, tillISO: String) async throws -> [Program] {
            try await endpoints.fetchPrograms(channelIds: channelIds, sinceISO: sinceISO, tillISO: tillISO)
        }
    }

    private let dataSource: any DataSource
    private let timeService: TimeService

    public private(set) var channels: [Channel] = []
    private var programsByChannel: [Go3ID: [Program]] = [:]
    private var fetchedRanges: [Go3ID: [Range<Int64>]] = [:]
    private var tickerTask: Task<Void, Never>?

    private let isoFormatter: ISO8601DateFormatter

    public init(dataSource: any DataSource, timeService: TimeService) {
        self.dataSource = dataSource
        self.timeService = timeService
        let fmt = ISO8601DateFormatter()
        fmt.formatOptions = [.withFullDate, .withTime, .withDashSeparatorInDate, .withColonSeparatorInTime, .withTimeZone]
        self.isoFormatter = fmt
    }

    public func loadChannels() async throws -> [Channel] {
        let fetched = try await dataSource.fetchChannels()
        self.channels = fetched
        return fetched
    }

    /// Rounds timestamp down/up to hour boundaries (`ROUNDING = 3600s` from `mod_1299`).
    public static func roundWindow(since: Date, till: Date) -> (sinceMs: Int64, tillMs: Int64) {
        let step = Constants.roundingSeconds
        let roundedSince = floor(since.timeIntervalSince1970 / step) * step
        let roundedTill = ceil(till.timeIntervalSince1970 / step) * step
        return (Int64(roundedSince * 1000.0), Int64(roundedTill * 1000.0))
    }

    /// Loads missing hour-rounded windows across channel chunks and synthesizes gap placeholders (`fillGaps`).
    public func ensurePrograms(for channelIds: [Go3ID], since: Date, till: Date) async throws {
        let window = Self.roundWindow(since: since, till: till)
        guard window.tillMs > window.sinceMs else { return }

        let targetRange = window.sinceMs..<window.tillMs
        let missingChannels = channelIds.filter { cid in
            !isRangeCovered(channelId: cid, range: targetRange)
        }
        guard !missingChannels.isEmpty else { return }

        let sinceStr = isoFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(window.sinceMs) / 1000.0))
        let tillStr = isoFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(window.tillMs) / 1000.0))

        // Chunk by `channelsRange * chunkMultiplier` (`mod_1386` fillProgramsInChunks)
        let chunkSize = max(1, Constants.channelsRange * Constants.chunkMultiplier)
        var chunks: [[Go3ID]] = []
        var idx = 0
        while idx < missingChannels.count {
            let end = min(missingChannels.count, idx + chunkSize)
            chunks.append(Array(missingChannels[idx..<end]))
            idx = end
        }

        let fetchedAll: [Program] = try await withThrowingTaskGroup(of: [Program].self) { group in
            for chunk in chunks {
                group.addTask {
                    try await self.dataSource.fetchPrograms(channelIds: chunk, sinceISO: sinceStr, tillISO: tillStr)
                }
            }
            var combined: [Program] = []
            for try await chunkPrograms in group {
                combined.append(contentsOf: chunkPrograms)
            }
            return combined
        }

        let nowMs = await timeService.nowTimestampMs()
        let grouped = Dictionary(grouping: fetchedAll, by: { $0.channelId })

        for cid in missingChannels {
            let existing = (programsByChannel[cid] ?? []).filter { !$0.isEmptyPlaceholder }
            let incoming = grouped[cid] ?? []
            var merged = Self.deduplicateAndSort(existing + incoming)

            if merged.count > Constants.programsMaxLength {
                merged = Array(merged.suffix(Constants.programsMaxLength))
            }

            let filled = Self.fillGaps(
                programs: merged,
                channelId: cid,
                sinceMs: window.sinceMs,
                tillMs: window.tillMs,
                nowMs: nowMs,
                isoFormatter: isoFormatter
            )
            programsByChannel[cid] = filled
            recordCoveredRange(channelId: cid, range: targetRange)
        }

        refreshCurrentProgramStatuses(nowMs: nowMs)
    }

    public func programs(for channelId: Go3ID) -> [Program] {
        programsByChannel[channelId] ?? []
    }

    public func currentProgram(for channelId: Go3ID, at nowMs: Int64? = nil) async -> Program? {
        let now = if let nowMs { nowMs } else { await timeService.nowTimestampMs() }
        return programsByChannel[channelId]?.first(where: { $0.sinceDateMs <= now && now < $0.tillDateMs })
    }

    public func nextProgram(for channelId: Go3ID, at nowMs: Int64? = nil) async -> Program? {
        let now = if let nowMs { nowMs } else { await timeService.nowTimestampMs() }
        return programsByChannel[channelId]?.first(where: { $0.sinceDateMs >= now })
    }

    /// Starts the 30-second progress/expiry update timer (`progressInterval: 30000` in `mod_1200`).
    public func startProgressUpdates(onTick: @escaping @Sendable ([Channel]) async -> Void) {
        tickerTask?.cancel()
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Constants.progressUpdateIntervalSeconds))
                guard !Task.isCancelled, let self else { break }
                let updatedChannels = await self.tickProgress()
                await onTick(updatedChannels)
            }
        }
    }

    public func stopProgressUpdates() {
        tickerTask?.cancel()
        tickerTask = nil
    }

    public func tickProgress() async -> [Channel] {
        let nowMs = await timeService.nowTimestampMs()
        refreshCurrentProgramStatuses(nowMs: nowMs)
        return channels
    }

    private func refreshCurrentProgramStatuses(nowMs: Int64) {
        for (cid, list) in programsByChannel {
            var updatedList = list
            for i in updatedList.indices {
                let prog = updatedList[i]
                let isCurrent = prog.sinceDateMs <= nowMs && nowMs < prog.tillDateMs
                updatedList[i].isCurrent = isCurrent
                if isCurrent, prog.tillDateMs > prog.sinceDateMs {
                    let elapsed = Double(nowMs - prog.sinceDateMs)
                    let total = Double(prog.tillDateMs - prog.sinceDateMs)
                    updatedList[i].progress = min(100.0, max(0.0, (elapsed / total) * 100.0))
                } else if nowMs >= prog.tillDateMs {
                    updatedList[i].progress = 100.0
                } else {
                    updatedList[i].progress = 0.0
                }
            }
            programsByChannel[cid] = updatedList
        }

        for i in channels.indices {
            let cid = channels[i].id
            let list = programsByChannel[cid] ?? []
            channels[i].currentProgram = list.first(where: { $0.sinceDateMs <= nowMs && nowMs < $0.tillDateMs })
            channels[i].nextProgram = list.first(where: { $0.sinceDateMs >= nowMs })
        }
    }

    private func isRangeCovered(channelId: Go3ID, range: Range<Int64>) -> Bool {
        guard let existing = fetchedRanges[channelId] else { return false }
        return existing.contains(where: { $0.lowerBound <= range.lowerBound && $0.upperBound >= range.upperBound })
    }

    private func recordCoveredRange(channelId: Go3ID, range: Range<Int64>) {
        var ranges = fetchedRanges[channelId] ?? []
        ranges.append(range)
        ranges.sort { $0.lowerBound < $1.lowerBound }

        var merged: [Range<Int64>] = []
        for r in ranges {
            if let last = merged.last, r.lowerBound <= last.upperBound {
                merged[merged.count - 1] = last.lowerBound..<max(last.upperBound, r.upperBound)
            } else {
                merged.append(r)
            }
        }
        fetchedRanges[channelId] = merged
    }

    private static func deduplicateAndSort(_ programs: [Program]) -> [Program] {
        var seen: Set<Go3ID> = []
        var unique: [Program] = []
        for prog in programs.sorted(by: { $0.sinceDateMs < $1.sinceDateMs }) {
            if seen.insert(prog.id).inserted {
                unique.append(prog)
            }
        }
        return unique
    }

    /// Inserts contiguous synthetic placeholders matching `ProgramsCollection.fillGaps` (`mod_1386`).
    public static func fillGaps(
        programs: [Program],
        channelId: Go3ID,
        sinceMs: Int64,
        tillMs: Int64,
        nowMs: Int64,
        isoFormatter: ISO8601DateFormatter
    ) -> [Program] {
        var result: [Program] = []
        var cursor = sinceMs

        for program in programs.sorted(by: { $0.sinceDateMs < $1.sinceDateMs }) {
            if program.tillDateMs <= sinceMs || program.sinceDateMs >= tillMs {
                result.append(program)
                continue
            }
            if program.sinceDateMs > cursor {
                result.append(createEmptyProgram(channelId: channelId, sinceMs: cursor, tillMs: program.sinceDateMs, nowMs: nowMs, isoFormatter: isoFormatter))
            }
            result.append(program)
            cursor = max(cursor, program.tillDateMs)
        }

        if cursor < tillMs {
            result.append(createEmptyProgram(channelId: channelId, sinceMs: cursor, tillMs: tillMs, nowMs: nowMs, isoFormatter: isoFormatter))
        }
        return result
    }

    private static func createEmptyProgram(
        channelId: Go3ID,
        sinceMs: Int64,
        tillMs: Int64,
        nowMs: Int64,
        isoFormatter: ISO8601DateFormatter
    ) -> Program {
        let sinceISO = isoFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(sinceMs) / 1000.0))
        let tillISO = isoFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(tillMs) / 1000.0))
        return Program(
            id: .string("empty-\(channelId)-\(sinceMs)-\(tillMs)"),
            channelId: channelId,
            title: nil,
            since: sinceISO,
            till: tillISO,
            sinceDateMs: sinceMs,
            tillDateMs: tillMs,
            isCurrent: sinceMs <= nowMs && nowMs < tillMs,
            isEmptyPlaceholder: true
        )
    }
}
