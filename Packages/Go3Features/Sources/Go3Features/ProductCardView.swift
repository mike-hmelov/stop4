#if canImport(SwiftUI)
import Go3Core
import Go3Models
import SwiftUI

/// Focusable 10-foot Apple TV poster/landscape card with progress indicator & semantic badge (`mod_1281`).
public struct ProductCardView: View {
    public let product: ProductSummary
    public let isKidsMode: Bool
    public let onSelect: () -> Void

    public init(product: ProductSummary, isKidsMode: Bool = false, onSelect: @escaping () -> Void) {
        self.product = product
        self.isKidsMode = isKidsMode
        self.onSelect = onSelect
    }

    public var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .topLeading) {
                    AsyncImage(url: product.preferredArtworkURL) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                        case .failure:
                            Rectangle()
                                .fill(Go3Theme.backgroundElevated)
                                .overlay {
                                    Image(systemName: "film")
                                        .font(.title)
                                        .foregroundStyle(Go3Theme.textSecondary)
                                }
                        default:
                            Rectangle().fill(Go3Theme.backgroundElevated)
                        }
                    }
                    .frame(width: 340, height: 192)
                    .clipped()

                    if let badge = product.badges?.first {
                        Text(badge)
                            .font(.caption2.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(badgeColor(for: badge))
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                            .padding(10)
                    }

                    if let bookmark = product.bookmark, bookmark.duration > 0 {
                        VStack {
                            Spacer()
                            ProgressView(value: min(1.0, max(0.0, bookmark.playTime / bookmark.duration)))
                                .tint(Go3Theme.accent(isKids: isKidsMode))
                                .padding(.horizontal, 8)
                                .padding(.bottom, 6)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Go3Theme.cardCornerRadius))

                Text(product.title)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .frame(width: 340, alignment: .leading)
            }
        }
        .buttonStyle(.card)
    }

    private func badgeColor(for badge: String) -> Color {
        switch badge {
        case "LIVE_NOW": return Go3Theme.badgeLive
        case "CATCH_UP": return Go3Theme.badgeCatchUp
        case "BITE_EXCLUSIVE": return Go3Theme.badgeExclusive
        case "PREMIERE": return Go3Theme.badgePremiere
        case "SOON": return Go3Theme.badgeSoon
        case "LAST_CHANCE": return Go3Theme.badgeLastChance
        default: return Go3Theme.accentPrimary
        }
    }
}
#endif
