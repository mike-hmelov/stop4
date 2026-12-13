#if canImport(SwiftUI)
import Go3Core
import Go3Models
import Go3Networking
import Go3Telemetry
import SwiftUI

/// tvOS Search view supporting Siri voice dictation via `.searchable` and persisted `StorageKey.searchHistory`.
public struct SearchView: View {
    let endpoints: Go3Endpoints
    let preferences: PreferencesStore
    let telemetry: EventTracker
    let isKidsMode: Bool
    let onSelectProduct: (ProductSummary) -> Void

    @State private var queryText = ""
    @State private var results: [ProductSummary] = []
    @State private var history: [String] = []
    @State private var isSearching = false

    private let columns = [
        GridItem(.adaptive(minimum: 340, maximum: 380), spacing: 36)
    ]

    public init(
        endpoints: Go3Endpoints,
        preferences: PreferencesStore,
        telemetry: EventTracker,
        isKidsMode: Bool = false,
        onSelectProduct: @escaping (ProductSummary) -> Void
    ) {
        self.endpoints = endpoints
        self.preferences = preferences
        self.telemetry = telemetry
        self.isKidsMode = isKidsMode
        self.onSelectProduct = onSelectProduct
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if queryText.isEmpty && !history.isEmpty {
                    Text("Recent Searches")
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                    ScrollView(.horizontal) {
                        HStack(spacing: 16) {
                            ForEach(history, id: \.self) { term in
                                Button(term) {
                                    queryText = term
                                    Task { await performSearch(term) }
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                }

                if isSearching {
                    ProgressView()
                } else if !results.isEmpty {
                    LazyVGrid(columns: columns, spacing: 36) {
                        ForEach(results) { item in
                            ProductCardView(product: item, isKidsMode: isKidsMode) {
                                onSelectProduct(item)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Go3Theme.horizontalMargin)
            .padding(.vertical, 36)
        }
        .background(Go3Theme.background(isKids: isKidsMode).ignoresSafeArea())
        .searchable(text: $queryText, prompt: "Search movies, series, channels")
        .onChange(of: queryText) { _, newValue in
            Task { await performSearch(newValue) }
        }
        .onAppear {
            history = preferences.codable([String].self, forKey: .searchHistory) ?? []
        }
    }

    private func performSearch(_ term: String) async {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            results = []
            return
        }
        isSearching = true
        defer { isSearching = false }

        await telemetry.appMonitor.saveSearchKeyword(trimmed)
        results = (try? await endpoints.search(query: trimmed).items) ?? []

        if !results.isEmpty {
            var updated = history.filter { $0 != trimmed }
            updated.insert(trimmed, at: 0)
            history = Array(updated.prefix(12))
            preferences.setCodable(history, forKey: .searchHistory)
        }
    }
}
#endif
