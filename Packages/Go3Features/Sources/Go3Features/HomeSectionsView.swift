#if canImport(SwiftUI)
import Go3Core
import Go3Models
import Go3Networking
import Go3Telemetry
import SwiftUI

/// Renders dynamic backend rails from `GET /api/products/sections/v2` (`mod_1493`).
public struct HomeSectionsView: View {
    let endpoints: Go3Endpoints
    let isKidsMode: Bool
    let telemetry: EventTracker
    let onSelectProduct: (ProductSummary) -> Void

    @State private var sections: [SectionContent] = []
    @State private var isLoading = true
    @State private var errorText: String?

    public init(
        endpoints: Go3Endpoints,
        isKidsMode: Bool,
        telemetry: EventTracker,
        onSelectProduct: @escaping (ProductSummary) -> Void
    ) {
        self.endpoints = endpoints
        self.isKidsMode = isKidsMode
        self.telemetry = telemetry
        self.onSelectProduct = onSelectProduct
    }

    public var body: some View {
        ScrollView(.vertical) {
            LazyVStack(alignment: .leading, spacing: Go3Theme.sectionSpacing) {
                if isLoading && sections.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 400)
                } else if let errorText, sections.isEmpty {
                    Text(errorText)
                        .foregroundStyle(Go3Theme.accentPrimary)
                } else {
                    ForEach(sections) { section in
                        VStack(alignment: .leading, spacing: 18) {
                            Text(section.title)
                                .font(.title2.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, Go3Theme.horizontalMargin)

                            ScrollView(.horizontal) {
                                LazyHStack(spacing: 28) {
                                    ForEach(section.elements) { item in
                                        ProductCardView(product: item, isKidsMode: isKidsMode) {
                                            Task {
                                                await telemetry.appMonitor.saveSectionReference(section.id.description)
                                                onSelectProduct(item)
                                            }
                                        }
                                    }
                                }
                                .padding(.horizontal, Go3Theme.horizontalMargin)
                                .padding(.vertical, 16)
                            }
                            .focusSection()
                        }
                    }
                }
            }
            .padding(.vertical, 40)
        }
        .background(Go3Theme.background(isKids: isKidsMode).ignoresSafeArea())
        .task {
            await telemetry.appMonitor.updateView("SECTIONS")
            await telemetry.emit(.showAppView(screen: "SECTIONS", previousScreen: nil))
            await loadSections()
        }
    }

    private func loadSections() async {
        isLoading = true
        defer { isLoading = false }
        do {
            sections = try await endpoints.fetchSections()
        } catch let apiError as Go3APIError {
            errorText = apiError.code.rawValue
        } catch {
            errorText = ErrorCode.networkError.rawValue
        }
    }
}
#endif
