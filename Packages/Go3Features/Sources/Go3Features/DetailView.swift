#if canImport(SwiftUI) && canImport(UIKit)
import Go3Auth
import Go3Core
import Go3Models
import Go3Networking
import Go3Player
import Go3Telemetry
import SwiftUI
/// Movie / Series / Episode detail view with Seasons picker, Favourite/Rating actions, and QR upsell fallback.
public struct DetailView: View {
    let initialProduct: ProductSummary
    let endpoints: Go3Endpoints
    let playerController: Go3PlayerController
    let profileService: ProfileService
    let telemetry: EventTracker
    let onPlayRequested: (ProductSummary) -> Void
    let onSelectRelated: (ProductSummary) -> Void

    @State private var product: ProductSummary
    @State private var seasons: [Season] = []
    @State private var selectedSeasonId: Go3ID?
    @State private var episodes: [Episode] = []
    @State private var recommendations: [ProductSummary] = []
    @State private var isFavourite: Bool = false
    @State private var showUpsellQR = false

    public init(
        product: ProductSummary,
        endpoints: Go3Endpoints,
        playerController: Go3PlayerController,
        profileService: ProfileService,
        telemetry: EventTracker,
        onPlayRequested: @escaping (ProductSummary) -> Void,
        onSelectRelated: @escaping (ProductSummary) -> Void
    ) {
        self.initialProduct = product
        self.endpoints = endpoints
        self.playerController = playerController
        self.profileService = profileService
        self.telemetry = telemetry
        self.onPlayRequested = onPlayRequested
        self.onSelectRelated = onSelectRelated
        self._product = State(initialValue: product)
        self._isFavourite = State(initialValue: product.favourite ?? false)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 40) {
                HStack(alignment: .top, spacing: 48) {
                    AsyncImage(url: product.preferredArtworkURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Rectangle().fill(Go3Theme.backgroundElevated)
                    }
                    .frame(width: 640, height: 360)
                    .clipShape(RoundedRectangle(cornerRadius: 18))

                    VStack(alignment: .leading, spacing: 20) {
                        Text(product.title)
                            .font(.largeTitle.bold())
                            .foregroundStyle(.white)

                        if let desc = product.description {
                            Text(desc)
                                .font(.body)
                                .foregroundStyle(Go3Theme.textSecondary)
                                .lineLimit(5)
                        }

                        HStack(spacing: 20) {
                            Button(product.paid ? "Play" : "Subscribe / Rent") {
                                if product.paid {
                                    onPlayRequested(product)
                                } else {
                                    showUpsellQR = true
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Go3Theme.accent(isKids: profileService.isKidsMode))

                            Button(isFavourite ? "Favourited" : "Add to Favourites") {
                                Task {
                                    let next = !isFavourite
                                    try? await endpoints.setFavourite(itemId: product.id, isFavourite: next)
                                    isFavourite = next
                                    if next {
                                        await telemetry.emit(.addToFavourites(productId: product.id))
                                    }
                                }
                            }
                            .buttonStyle(.bordered)

                            Button("Like") {
                                Task {
                                    try? await endpoints.rateItem(itemId: product.id, positive: true)
                                    await telemetry.emit(.rateContent(productId: product.id, positive: true))
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding(.horizontal, Go3Theme.horizontalMargin)

                if !seasons.isEmpty {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(spacing: 16) {
                            ForEach(seasons) { season in
                                Button(season.title ?? "Season \(season.number ?? 1)") {
                                    selectedSeasonId = season.id
                                    Task {
                                        episodes = (try? await endpoints.fetchEpisodes(serialId: product.id, seasonId: season.id)) ?? []
                                    }
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        .padding(.horizontal, Go3Theme.horizontalMargin)

                        ScrollView(.horizontal) {
                            LazyHStack(spacing: 24) {
                                ForEach(episodes) { ep in
                                    let epSummary = ProductSummary(
                                        id: ep.id,
                                        type: .episode,
                                        title: ep.title,
                                        description: ep.description,
                                        cover: ep.cover,
                                        images: ep.images,
                                        paid: ep.paid ?? product.paid,
                                        duration: ep.duration,
                                        bookmark: ep.bookmark
                                    )
                                    ProductCardView(product: epSummary, isKidsMode: profileService.isKidsMode) {
                                        onPlayRequested(epSummary)
                                    }
                                }
                            }
                            .padding(.horizontal, Go3Theme.horizontalMargin)
                        }
                    }
                }

                if !recommendations.isEmpty {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Recommended")
                            .font(.title2.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, Go3Theme.horizontalMargin)

                        ScrollView(.horizontal) {
                            LazyHStack(spacing: 28) {
                                ForEach(recommendations) { rel in
                                    ProductCardView(product: rel, isKidsMode: profileService.isKidsMode) {
                                        onSelectRelated(rel)
                                    }
                                }
                            }
                            .padding(.horizontal, Go3Theme.horizontalMargin)
                        }
                    }
                }
            }
            .padding(.vertical, 48)
        }
        .background(Go3Theme.background(isKids: profileService.isKidsMode).ignoresSafeArea())
        .task {
            await loadDetails()
        }
        .sheet(isPresented: $showUpsellQR) {
            VStack(spacing: 24) {
                Text("Subscribe on go3.lv")
                    .font(.title.bold())
                QRCodeImageView(content: "https://go3.lv/bundles/\(product.id)")
                    .frame(width: 240, height: 240)
                    .padding(16)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding(60)
        }
    }

    private func loadDetails() async {
        if let detailed = try? await endpoints.fetchProductDetail(id: initialProduct.id, type: initialProduct.type) {
            product = detailed
            isFavourite = detailed.favourite ?? isFavourite
        }
        if product.type == .serial {
            seasons = (try? await endpoints.fetchSeasons(serialId: product.id)) ?? []
            if let firstSeason = seasons.first {
                selectedSeasonId = firstSeason.id
                episodes = (try? await endpoints.fetchEpisodes(serialId: product.id, seasonId: firstSeason.id)) ?? []
            }
        }
        recommendations = (try? await endpoints.fetchRecommendations(itemId: product.id, profileUid: profileService.activeProfile?.uid)) ?? []
    }
}
#endif
