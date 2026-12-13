import Foundation

/// Flexible ID representation (Go3 backend alternates between integer and string product IDs across endpoints).
public enum Go3ID: Codable, Hashable, Sendable, CustomStringConvertible {
    case int(Int)
    case string(String)

    public var description: String {
        switch self {
        case .int(let value): return String(value)
        case .string(let value): return value
        }
    }

    public var intValue: Int? {
        switch self {
        case .int(let value): return value
        case .string(let value): return Int(value)
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            self = .int(intVal)
        } else if let strVal = try? container.decode(String.self) {
            self = .string(strVal)
        } else {
            throw DecodingError.typeMismatch(
                Go3ID.self,
                DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Expected Int or String ID")
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .int(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        }
    }
}

public struct CategoryRef: Codable, Hashable, Sendable {
    public let id: Go3ID
    public let key: String?
    public let name: String?

    public init(id: Go3ID, key: String? = nil, name: String? = nil) {
        self.id = id
        self.key = key
        self.name = name
    }
}

public struct ThumbScoreSummary: Codable, Hashable, Sendable {
    public let positiveRatings: Int?
    public let positiveRatingsPercentage: Double?
    public let totalRatings: Int?

    public init(positiveRatings: Int? = nil, positiveRatingsPercentage: Double? = nil, totalRatings: Int? = nil) {
        self.positiveRatings = positiveRatings
        self.positiveRatingsPercentage = positiveRatingsPercentage
        self.totalRatings = totalRatings
    }
}

/// Unified catalog card model for sections, rails, search, and detail views (`Record` / `ProductMap`).
public struct ProductSummary: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let type: ProductType
    public let title: String
    public let description: String?
    public let cover: String?
    public let images: [String: String]?
    public let paid: Bool
    public let geolocked: Bool?
    public let availableTill: String?
    public let duration: Int?
    public let releaseYear: Int?
    public let ageRating: String?
    public let badges: [String]?
    public let favourite: Bool?
    public let score: Double?
    public let thumbScore: ThumbScoreSummary?
    public let bookmark: Bookmark?
    public let mainCategory: CategoryRef?
    public let serialId: Go3ID?
    public let seasonNumber: Int?
    public let episodeNumber: Int?
    public let currentProgram: Program?
    public let nextProgram: Program?

    public init(
        id: Go3ID,
        type: ProductType,
        title: String,
        description: String? = nil,
        cover: String? = nil,
        images: [String: String]? = nil,
        paid: Bool = true,
        geolocked: Bool? = nil,
        availableTill: String? = nil,
        duration: Int? = nil,
        releaseYear: Int? = nil,
        ageRating: String? = nil,
        badges: [String]? = nil,
        favourite: Bool? = nil,
        score: Double? = nil,
        thumbScore: ThumbScoreSummary? = nil,
        bookmark: Bookmark? = nil,
        mainCategory: CategoryRef? = nil,
        serialId: Go3ID? = nil,
        seasonNumber: Int? = nil,
        episodeNumber: Int? = nil,
        currentProgram: Program? = nil,
        nextProgram: Program? = nil
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.description = description
        self.cover = cover
        self.images = images
        self.paid = paid
        self.geolocked = geolocked
        self.availableTill = availableTill
        self.duration = duration
        self.releaseYear = releaseYear
        self.ageRating = ageRating
        self.badges = badges
        self.favourite = favourite
        self.score = score
        self.thumbScore = thumbScore
        self.bookmark = bookmark
        self.mainCategory = mainCategory
        self.serialId = serialId
        self.seasonNumber = seasonNumber
        self.episodeNumber = episodeNumber
        self.currentProgram = currentProgram
        self.nextProgram = nextProgram
    }

    /// Best image URL preference order for 16:9 / poster TV cards.
    public var preferredArtworkURL: URL? {
        let candidates = [
            cover,
            images?["16x9"],
            images?["16x7"],
            images?["3x4"],
            images?.values.first
        ]
        for candidate in candidates {
            if let str = candidate, let url = URL(string: str) {
                return url
            }
        }
        return nil
    }
}

public struct Vod: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let title: String
    public let description: String?
    public let cover: String?
    public let images: [String: String]?
    public let paid: Bool
    public let availableTill: String?
    public let duration: Int?
    public let bookmark: Bookmark?
    public let favourite: Bool?
    public let score: Double?
    public let thumbScore: ThumbScoreSummary?
}

public struct Serial: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let title: String
    public let description: String?
    public let cover: String?
    public let images: [String: String]?
    public let paid: Bool
    public let availableTill: String?
    public let favourite: Bool?
    public let score: Double?
    public let thumbScore: ThumbScoreSummary?
}

public struct Season: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let serialId: Go3ID?
    public let number: Int?
    public let title: String?
    public let paid: Bool?
}

public struct Episode: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let title: String
    public let description: String?
    public let cover: String?
    public let images: [String: String]?
    public let paid: Bool?
    public let season: Int?
    public let seriesNumber: Int?
    public let duration: Int?
    public let bookmark: Bookmark?
    public let favourite: Bool?
}

public struct Channel: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let title: String
    public let number: Int?
    public let logo: String?
    public let cover: String?
    public let paid: Bool
    public let favourite: Bool?
    public let catchupAvailable: Bool?
    public var currentProgram: Program?
    public var nextProgram: Program?

    public init(
        id: Go3ID,
        title: String,
        number: Int? = nil,
        logo: String? = nil,
        cover: String? = nil,
        paid: Bool = true,
        favourite: Bool? = nil,
        catchupAvailable: Bool? = nil,
        currentProgram: Program? = nil,
        nextProgram: Program? = nil
    ) {
        self.id = id
        self.title = title
        self.number = number
        self.logo = logo
        self.cover = cover
        self.paid = paid
        self.favourite = favourite
        self.catchupAvailable = catchupAvailable
        self.currentProgram = currentProgram
        self.nextProgram = nextProgram
    }
}

/// EPG program slot matching `Program` (`mod_1489`) & `ProgramsCollection` (`mod_1386`).
public struct Program: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let channelId: Go3ID
    public let title: String?
    public let description: String?
    public let since: String
    public let till: String
    public let sinceDateMs: Int64
    public let tillDateMs: Int64
    public let durationSeconds: Int
    public var isCurrent: Bool
    public var progress: Double
    public let live: Bool
    public let isEmptyPlaceholder: Bool
    public let bookmark: Bookmark?
    public let mainCategory: CategoryRef?

    public init(
        id: Go3ID,
        channelId: Go3ID,
        title: String?,
        description: String? = nil,
        since: String,
        till: String,
        sinceDateMs: Int64,
        tillDateMs: Int64,
        durationSeconds: Int? = nil,
        isCurrent: Bool = false,
        progress: Double = 0,
        live: Bool = false,
        isEmptyPlaceholder: Bool = false,
        bookmark: Bookmark? = nil,
        mainCategory: CategoryRef? = nil
    ) {
        self.id = id
        self.channelId = channelId
        self.title = title
        self.description = description
        self.since = since
        self.till = till
        self.sinceDateMs = sinceDateMs
        self.tillDateMs = tillDateMs
        self.durationSeconds = durationSeconds ?? max(0, Int((tillDateMs - sinceDateMs) / 1000))
        self.isCurrent = isCurrent
        self.progress = progress
        self.live = live
        self.isEmptyPlaceholder = isEmptyPlaceholder
        self.bookmark = bookmark
        self.mainCategory = mainCategory
    }
}

public struct SectionContent: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let title: String
    public let layout: String?
    public let elements: [ProductSummary]
    public let elementsLimit: Int?
    public let autoplay: Bool?
    public let displayDuration: Int?

    public init(
        id: Go3ID,
        title: String,
        layout: String? = nil,
        elements: [ProductSummary] = [],
        elementsLimit: Int? = nil,
        autoplay: Bool? = nil,
        displayDuration: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.layout = layout
        self.elements = elements
        self.elementsLimit = elementsLimit
        self.autoplay = autoplay
        self.displayDuration = displayDuration
    }
}

public struct CategoryNode: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let name: String
    public let key: String?
    public let subcategories: [CategoryNode]?

    public init(id: Go3ID, name: String, key: String? = nil, subcategories: [CategoryNode]? = nil) {
        self.id = id
        self.name = name
        self.key = key
        self.subcategories = subcategories
    }
}

public struct PagedResponse<Item: Codable & Sendable>: Codable, Sendable {
    public let items: [Item]
    public let totalCount: Int?
    public let firstResult: Int?
    public let maxResults: Int?

    public init(items: [Item], totalCount: Int? = nil, firstResult: Int? = nil, maxResults: Int? = nil) {
        self.items = items
        self.totalCount = totalCount
        self.firstResult = firstResult
        self.maxResults = maxResults
    }
}
