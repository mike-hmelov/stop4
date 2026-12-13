import Foundation

/// Synchronizes client wall-clock offset against backend `/time` (mod_1500).
public actor TimeService {
    private var clientTimeOffsetSeconds: TimeInterval = 0
    public private(set) var isSynchronized: Bool = false

    public init() {}

    public func synchronize(serverTimestampSeconds: TimeInterval, clientReference: Date = Date()) {
        clientTimeOffsetSeconds = serverTimestampSeconds - clientReference.timeIntervalSince1970
        isSynchronized = true
    }

    public func nowDate(clientReference: Date = Date()) -> Date {
        clientReference.addingTimeInterval(clientTimeOffsetSeconds)
    }

    public func nowTimestampMs(clientReference: Date = Date()) -> Int64 {
        Int64((nowDate(clientReference: clientReference).timeIntervalSince1970 * 1000.0).rounded())
    }

    public func isNowBetweenDates(since: Date, till: Date, clientReference: Date = Date()) -> Bool {
        let current = nowDate(clientReference: clientReference)
        return current >= since && current < till
    }

    public func isFutureDate(_ date: Date, clientReference: Date = Date()) -> Bool {
        date > nowDate(clientReference: clientReference)
    }
}
