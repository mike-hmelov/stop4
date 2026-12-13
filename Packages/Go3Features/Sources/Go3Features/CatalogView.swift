#if canImport(SwiftUI)
import Go3Core
import Go3Models
import Go3Networking
import SwiftUI

/// Paginated VOD/Category grid browser (`GET /api/products/vods/list`).
public struct CatalogView: View {
    let endpoints: Go3Endpoints
    let categoryId: Go3ID?
    let title: String
    let isKidsMode: Bool
    let onSelectProduct: (ProductSummary) -> Void

    @State private var items: [ProductSummary] = []
    @State private var isLoading = false

    private let columns = [
        GridItem(.adaptive(minimum: 340, maximum: 380), spacing: 36)
    ]

    public init(
        endpoints: Go3Endpoints,
        categoryId: Go3ID? = nil,
        title: String = "Catalog",
        isKidsMode: Bool = false,
        onSelectProduct: @escaping (ProductSummary) -> Void
    ) {
        self.endpoints = endpoints
        self.categoryId = categoryId
        self.title = title
        self.isKidsMode = isKidsMode
        self.onSelectProduct = onSelectProduct
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text(title)
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)

                if isLoading && items.isEmpty {
                    ProgressView()
                } else {
                    LazyVGrid(columns: columns, spacing: 36) {
                        ForEach(items) { item in
                            ProductCardView(product: item, isKidsMode: isKidsMode) {
                                onSelectProduct(item)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Go3Theme.horizontalMargin)
            .padding(.vertical, 40)
        }
        .background(Go3Theme.background(isKids: isKidsMode).ignoresSafeArea())
        .task {
            isLoading = true
            defer { isLoading = false }
            items = (try? await endpoints.fetchCatalog(firstResult: 0, maxResults: 40, categoryId: categoryId).items) ?? []
        }
    }
}
#endif
