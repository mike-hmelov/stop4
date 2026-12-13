#if canImport(SwiftUI) && canImport(UIKit)
import Go3Core
import Go3EPG
import Go3Models
import Go3Telemetry
import SwiftUI
/// Live TV EPG timeline view wrapping `LiveManagerActor` and 2D UIKit `EPGGridView`.
public struct LiveTVView: View {
    let liveManager: LiveManagerActor
    let timeService: TimeService
    let telemetry: EventTracker
    let isKidsMode: Bool
    let onPlayChannelProgram: (Channel, Program) -> Void

    @State private var channels: [Channel] = []
    @State private var programsByChannel: [Go3ID: [Program]] = [:]
    @State private var timelineStartMs: Int64 = 0
    @State private var timelineEndMs: Int64 = 0
    @State private var isLoading = true

    public init(
        liveManager: LiveManagerActor,
        timeService: TimeService,
        telemetry: EventTracker,
        isKidsMode: Bool = false,
        onPlayChannelProgram: @escaping (Channel, Program) -> Void
    ) {
        self.liveManager = liveManager
        self.timeService = timeService
        self.telemetry = telemetry
        self.isKidsMode = isKidsMode
        self.onPlayChannelProgram = onPlayChannelProgram
    }

    public var body: some View {
        ZStack {
            Go3Theme.background(isKids: isKidsMode).ignoresSafeArea()

            if isLoading && channels.isEmpty {
                ProgressView("Loading Live TV...")
                    .tint(.white)
            } else {
                EPGGridView(
                    channels: channels,
                    programsByChannel: programsByChannel,
                    timelineStartMs: timelineStartMs,
                    timelineEndMs: timelineEndMs
                ) { channel, program in
                    onPlayChannelProgram(channel, program)
                }
            }
        }
        .task {
            await loadEPGWindow()
            await liveManager.startProgressUpdates { updated in
                Task { @MainActor in
                    self.channels = updated
                }
            }
        }
        .onDisappear {
            Task { await liveManager.stopProgressUpdates() }
        }
    }

    private func loadEPGWindow() async {
        isLoading = true
        defer { isLoading = false }

        do {
            let loadedChannels = try await liveManager.loadChannels()
            let now = await timeService.nowDate()
            let since = now.addingTimeInterval(-3600 * 3)
            let till = now.addingTimeInterval(3600 * 6)
            let rounded = LiveManagerActor.roundWindow(since: since, till: till)
            timelineStartMs = rounded.sinceMs
            timelineEndMs = rounded.tillMs

            try await liveManager.ensurePrograms(for: loadedChannels.map(\.id), since: since, till: till)
            var map: [Go3ID: [Program]] = [:]
            for ch in loadedChannels {
                map[ch.id] = await liveManager.programs(for: ch.id)
            }
            channels = await liveManager.channels
            programsByChannel = map
        } catch {}
    }
}
#endif
