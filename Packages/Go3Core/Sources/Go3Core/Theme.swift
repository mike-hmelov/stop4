#if canImport(SwiftUI)
import SwiftUI

/// Visual tokens for Go3 tvOS mirroring `mod_765` / `mod_1281` palette & kids theme adaptation.
public enum Go3Theme {
    public static let backgroundPrimary = Color(red: 0.06, green: 0.07, blue: 0.09)
    public static let backgroundElevated = Color(red: 0.11, green: 0.13, blue: 0.17)
    public static let backgroundKids = Color(red: 0.11, green: 0.10, blue: 0.22)
    public static let accentPrimary = Color(red: 0.94, green: 0.24, blue: 0.35)
    public static let accentKids = Color(red: 0.20, green: 0.72, blue: 0.95)
    public static let textPrimary = Color.white
    public static let textSecondary = Color.white.opacity(0.70)

    // Badge colors mapped from `mod_1281`
    public static let badgeLive = Color.red
    public static let badgeCatchUp = Color.orange
    public static let badgeExclusive = Color.purple
    public static let badgePremiere = Color(red: 0.94, green: 0.24, blue: 0.35)
    public static let badgeSoon = Color.blue
    public static let badgeLastChance = Color.yellow

    // 10-foot tvOS layout spacing
    public static let horizontalMargin: CGFloat = 80
    public static let sectionSpacing: CGFloat = 48
    public static let cardCornerRadius: CGFloat = 14

    public static func background(isKids: Bool) -> Color {
        isKids ? backgroundKids : backgroundPrimary
    }

    public static func accent(isKids: Bool) -> Color {
        isKids ? accentKids : accentPrimary
    }
}
#endif
