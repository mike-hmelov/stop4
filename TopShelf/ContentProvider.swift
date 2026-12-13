import Foundation
import Go3Core
import Go3Models
#if canImport(TVServices)
@preconcurrency import TVServices

/// Apple TV Top Shelf extension surfacing Continue Watching items from shared App Group `UserDefaults`.
public final class ContentProvider: TVTopShelfContentProvider {
    private let environment = Go3Environment.productionLV

    public override func loadTopShelfContent() async -> (any TVTopShelfContent)? {
        let preferences = PreferencesStore(suiteName: environment.appGroupIdentifier)
        let items = preferences.codable([ProductSummary].self, forKey: .topShelfItems) ?? []
        guard !items.isEmpty else { return nil }

        let shelfItems: [TVTopShelfSectionedItem] = items.map { product in
            let item = TVTopShelfSectionedItem(identifier: product.id.description)
            item.title = product.title
            item.imageShape = .hdtv
            if let artwork = product.preferredArtworkURL {
                item.setImageURL(artwork, for: .screenScale1x)
                item.setImageURL(artwork, for: .screenScale2x)
            }
            if let bookmark = product.bookmark, bookmark.duration > 0 {
                item.playbackProgress = min(1.0, max(0.0, bookmark.playTime / bookmark.duration))
            }
            if let link = URL(string: "https://go3.lv/vod/item,\(product.id)") {
                item.displayAction = TVTopShelfAction(url: link)
                item.playAction = TVTopShelfAction(url: link)
            }
            return item
        }

        let section = TVTopShelfItemCollection(items: shelfItems)
        section.title = "Continue Watching"
        return TVTopShelfSectionedContent(sections: [section])
    }
}
#endif
