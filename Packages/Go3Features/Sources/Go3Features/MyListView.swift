#if canImport(SwiftUI)
import Go3Core
import Go3Models
import Go3Networking
import SwiftUI

/// Continue Watching, Favourites, Scheduled Reminders, and Order History tabs (`mod_3237`, `3221`, `3227`, `4118`, `3230`).
public struct MyListView: View {
    public enum Segment: String, CaseIterable, Identifiable {
        case continueWatching = "Continue Watching"
        case favourites = "Favourites"
        case reminders = "Reminders"
        case orders = "Orders"

        public var id: String { rawValue }
    }

    let endpoints: Go3Endpoints
    let isKidsMode: Bool
    let onSelectProduct: (ProductSummary) -> Void

    @State private var selectedSegment: Segment = .continueWatching
    @State private var continueWatching: [ProductSummary] = []
    @State private var favourites: [ProductSummary] = []
    @State private var reminders: [Reminder] = []
    @State private var orders: [Order] = []

    private let columns = [
        GridItem(.adaptive(minimum: 340, maximum: 380), spacing: 36)
    ]

    public init(
        endpoints: Go3Endpoints,
        isKidsMode: Bool = false,
        onSelectProduct: @escaping (ProductSummary) -> Void
    ) {
        self.endpoints = endpoints
        self.isKidsMode = isKidsMode
        self.onSelectProduct = onSelectProduct
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                Picker("My List", selection: $selectedSegment) {
                    ForEach(Segment.allCases) { segment in
                        Text(segment.rawValue).tag(segment)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Go3Theme.horizontalMargin)

                switch selectedSegment {
                case .continueWatching:
                    LazyVGrid(columns: columns, spacing: 36) {
                        ForEach(continueWatching) { item in
                            ProductCardView(product: item, isKidsMode: isKidsMode) {
                                onSelectProduct(item)
                            }
                        }
                    }
                    .padding(.horizontal, Go3Theme.horizontalMargin)

                case .favourites:
                    LazyVGrid(columns: columns, spacing: 36) {
                        ForEach(favourites) { item in
                            ProductCardView(product: item, isKidsMode: isKidsMode) {
                                onSelectProduct(item)
                            }
                        }
                    }
                    .padding(.horizontal, Go3Theme.horizontalMargin)

                case .reminders:
                    LazyVStack(alignment: .leading, spacing: 16) {
                        ForEach(reminders) { rem in
                            HStack {
                                Text(rem.title ?? "Reminder #\(rem.id)")
                                    .font(.headline)
                                Spacer()
                                if let since = rem.since {
                                    Text(since).foregroundStyle(Go3Theme.textSecondary)
                                }
                            }
                            .padding()
                            .background(Go3Theme.backgroundElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .padding(.horizontal, Go3Theme.horizontalMargin)

                case .orders:
                    LazyVStack(alignment: .leading, spacing: 16) {
                        ForEach(orders) { ord in
                            HStack {
                                Text(ord.title ?? "Order #\(ord.id)")
                                    .font(.headline)
                                Spacer()
                                Text(ord.status ?? "")
                                    .foregroundStyle(Go3Theme.textSecondary)
                            }
                            .padding()
                            .background(Go3Theme.backgroundElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .padding(.horizontal, Go3Theme.horizontalMargin)
                }
            }
            .padding(.vertical, 40)
        }
        .background(Go3Theme.background(isKids: isKidsMode).ignoresSafeArea())
        .task {
            continueWatching = (try? await endpoints.fetchContinueWatching()) ?? []
            favourites = (try? await endpoints.fetchFavourites()) ?? []
            reminders = (try? await endpoints.fetchReminders()) ?? []
            orders = (try? await endpoints.fetchOrders()) ?? []
        }
    }
}
#endif
