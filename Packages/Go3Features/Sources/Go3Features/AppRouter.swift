import Foundation
import Go3Models
import Observation

/// Typed tvOS routes covering Go3's `ScreenName` catalog (`mod_1362`) adapted for Apple TV.
public enum AppRoute: Hashable, Sendable {
    case detail(id: Go3ID, type: ProductType?)
    case catalog(categoryId: Go3ID?, title: String)
    case liveTV(channelId: Go3ID?)
    case streamLimit
    case profiles
    case settings
}

/// Parses `https://go3.lv` Universal Links replicating `getLinking()` comma-delimited ID parsing (`mod_4363`).
public enum DeepLinkParser {
    /// Extracts numeric/string ID from web slug segments formatted like `some-title,12345` via `.split(",")[1]`.
    public static func extractCommaID(from segment: String) -> Go3ID? {
        let parts = segment.split(separator: ",", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        let raw = String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        if let intVal = Int(raw) {
            return .int(intVal)
        }
        return .string(raw)
    }

    public static func parse(_ url: URL) -> AppRoute? {
        guard let host = url.host?.lowercased(), host == "go3.lv" || host.hasSuffix(".go3.lv") else {
            return nil
        }

        let pathSegments = url.pathComponents.filter { $0 != "/" }
        guard let first = pathSegments.first?.lowercased() else {
            return nil
        }

        if first == "profiles" {
            return .profiles
        }
        if first == "live_tv" || first == "tv" || first == "channels" {
            let channelID = pathSegments.dropFirst().last.flatMap(extractCommaID(from:))
            return .liveTV(channelId: channelID)
        }
        if first == "categories" || first == "catalog" {
            let catID = pathSegments.dropFirst().last.flatMap(extractCommaID(from:))
            return .catalog(categoryId: catID, title: "Catalog")
        }
        if let id = pathSegments.last.flatMap(extractCommaID(from:)) {
            let guessedType: ProductType? = first.contains("serial") ? .serial : (first.contains("vod") ? .vod : nil)
            return .detail(id: id, type: guessedType)
        }
        return nil
    }
}

@MainActor
@Observable
public final class AppRouter {
    public var selectedTabName: String = "SECTIONS"
    public var navigationPath: [AppRoute] = []
    public var pendingDeepLinkRoute: AppRoute?

    public init() {}

    public func push(_ route: AppRoute) {
        navigationPath.append(route)
    }

    public func handleUniversalLink(_ url: URL, needsProfilePicker: Bool) {
        guard let route = DeepLinkParser.parse(url) else { return }
        if needsProfilePicker && route != .profiles {
            pendingDeepLinkRoute = route
        } else {
            push(route)
        }
    }

    public func flushPendingDeepLink() {
        if let pending = pendingDeepLinkRoute {
            pendingDeepLinkRoute = nil
            push(pending)
        }
    }
}
