import Foundation
import Go3Models
import Go3Networking

/// Manages stream concurrency pre-flight check (`mod_3311`) and periodic `/prolongUrl` keepalive (`mod_3748`).
public actor VideoSessionProlonger {
    private let endpoints: Go3Endpoints
    private var activeProlongURL: String?
    private var loopTask: Task<Void, Never>?
    private var isBackgrounded: Bool = false

    public var onSessionExpired: (@Sendable () async -> Void)?

    public init(endpoints: Go3Endpoints) {
        self.endpoints = endpoints
    }

    public func setSessionExpiredHandler(_ handler: @escaping @Sendable () async -> Void) {
        self.onSessionExpired = handler
    }

    public func checkAvailability() async throws {
        let availability = try await endpoints.checkStreamAvailability()
        if availability.limitReached {
            throw ErrorCode.videoSessionLimitExceeded
        }
    }

    public func start(videoSession: VideoSession?) {
        stopLoopOnly()
        guard let videoSession else { return }
        let prolongURL = videoSession.prolongUrl
        let interval = max(15, videoSession.prolongInterval ?? 60)
        self.activeProlongURL = prolongURL

        loopTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                guard !Task.isCancelled, let self else { break }
                let background = await self.isBackgrounded
                if background { continue }

                do {
                    try await self.endpoints.prolongVideoSession(prolongUrl: prolongURL)
                } catch let apiError as Go3APIError where apiError.code == .videoSessionExpired || apiError.code == .videoSessionLimitExceeded {
                    await self.notifyExpired()
                    break
                } catch {
                    // Transient network failures keep session alive until fatal expiry or explicit stop.
                    continue
                }
            }
        }
    }

    public func setBackgrounded(_ backgrounded: Bool) async {
        let wasBackgrounded = isBackgrounded
        isBackgrounded = backgrounded
        if wasBackgrounded && !backgrounded, let url = activeProlongURL {
            do {
                try await endpoints.prolongVideoSession(prolongUrl: url)
            } catch let apiError as Go3APIError where apiError.code == .videoSessionExpired || apiError.code == .videoSessionLimitExceeded {
                await notifyExpired()
            } catch {}
        }
    }

    public func stopAndRelease() async {
        stopLoopOnly()
        if let url = activeProlongURL {
            activeProlongURL = nil
            try? await endpoints.releaseVideoSession(prolongUrl: url)
        }
    }

    private func stopLoopOnly() {
        loopTask?.cancel()
        loopTask = nil
    }

    private func notifyExpired() async {
        if let handler = onSessionExpired {
            await handler()
        }
    }
}
