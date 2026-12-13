import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Go3Core
import Go3Models
#if canImport(UIKit)
import UIKit
#endif

/// Constructs Go3 standard request headers (`getHeaders` in `mod_1365`/`mod_4000`).
public struct HeaderBuilder: Sendable {
    public let deviceUID: String
    public let appVersion: String
    public let deviceInfoString: String

    public init(
        deviceUID: String,
        appVersion: String? = nil,
        deviceInfoString: String? = nil
    ) {
        self.deviceUID = deviceUID
        self.appVersion = appVersion
            ?? (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)
            ?? "2.6.5"

        if let deviceInfoString {
            self.deviceInfoString = deviceInfoString
        } else {
            #if os(tvOS)
            let osVersion = ProcessInfo.processInfo.operatingSystemVersionString
            self.deviceInfoString = "Apple TV; tvOS \(osVersion)"
            #else
            self.deviceInfoString = "AppleTV-tvOS"
            #endif
        }
    }

    public func buildHeaders(
        profileUID: String?,
        correlationPrefix: String = "tvos_"
    ) -> [String: String] {
        var headers: [String: String] = [
            HeaderType.appVersion: appVersion,
            HeaderType.deviceInfo: deviceInfoString,
            HeaderType.deviceUid: deviceUID,
            HeaderType.correlationId: correlationPrefix + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased(),
            HeaderType.contentType: "application/json"
        ]
        if let profileUID, !profileUID.isEmpty {
            headers[HeaderType.profileUid] = profileUID
        }
        return headers
    }
}
