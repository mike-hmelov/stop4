import Foundation

public struct Subscriber: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let email: String?
    public let msisdn: String?
    public let status: String?
    public let tier: SubscriberTier?
    public let dob: String?
    public let gender: String?
    public let sso: String?
    public let tester: Bool?
    public let activeProfileId: Go3ID?
    public let kids: Bool?
    public let tenant: String?

    public init(
        id: Go3ID,
        email: String? = nil,
        msisdn: String? = nil,
        status: String? = nil,
        tier: SubscriberTier? = nil,
        dob: String? = nil,
        gender: String? = nil,
        sso: String? = nil,
        tester: Bool? = nil,
        activeProfileId: Go3ID? = nil,
        kids: Bool? = nil,
        tenant: String? = nil
    ) {
        self.id = id
        self.email = email
        self.msisdn = msisdn
        self.status = status
        self.tier = tier
        self.dob = dob
        self.gender = gender
        self.sso = sso
        self.tester = tester
        self.activeProfileId = activeProfileId
        self.kids = kids
        self.tenant = tenant
    }

    public var isFreemium: Bool {
        tier == .freemium || tier == .tier0
    }
}

public struct Profile: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let uid: String
    public let nickname: String
    public let avatar: String?
    public let kids: Bool
    public let maxRating: Int?

    public init(id: Go3ID, uid: String, nickname: String, avatar: String? = nil, kids: Bool = false, maxRating: Int? = nil) {
        self.id = id
        self.uid = uid
        self.nickname = nickname
        self.avatar = avatar
        self.kids = kids
        self.maxRating = maxRating
    }
}

public struct Avatar: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let url: String
    public let kids: Bool?

    public init(id: Go3ID, url: String, kids: Bool? = nil) {
        self.id = id
        self.url = url
        self.kids = kids
    }
}

public struct Bookmark: Codable, Hashable, Sendable {
    public let id: Go3ID?
    public let bookmarkId: Go3ID?
    public let itemId: Go3ID?
    public let playTime: Double
    public let duration: Double
    public let percentageWatched: Double?
    public let watched: Bool?
    public let watchedAt: String?
    public let creditsTime: Double?

    public init(
        id: Go3ID? = nil,
        bookmarkId: Go3ID? = nil,
        itemId: Go3ID? = nil,
        playTime: Double,
        duration: Double,
        percentageWatched: Double? = nil,
        watched: Bool? = nil,
        watchedAt: String? = nil,
        creditsTime: Double? = nil
    ) {
        self.id = id
        self.bookmarkId = bookmarkId
        self.itemId = itemId
        self.playTime = playTime
        self.duration = duration
        self.percentageWatched = percentageWatched
        self.watched = watched
        self.watchedAt = watchedAt
        self.creditsTime = creditsTime
    }
}

public struct Reminder: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let itemId: Go3ID?
    public let title: String?
    public let since: String?
    public let channelId: Go3ID?
}

public struct PaymentSchedule: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let price: Double
    public let finalPrice: Double
    public let totalPrice: Double
    public let period: String?
    public let specialOffer: Bool?
}

public struct BundleProduct: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let title: String
    public let description: String?
    public let bundleType: BundleType
    public let billingFrequency: String?
    public let purchasable: Bool?
    public let paymentSchedules: [PaymentSchedule]?
}

public struct Order: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let title: String?
    public let status: String?
    public let amount: Double?
    public let currency: String?
    public let createdAt: String?
}

public struct Agreement: Codable, Hashable, Identifiable, Sendable {
    public let id: Go3ID
    public let name: String
    public let text: String?
    public let required: Bool
    public var accepted: Bool
}

public struct MenuItem: Codable, Hashable, Identifiable, Sendable {
    public var id: String { "\(name)-\(url ?? "")" }
    public let name: String
    public let title: String?
    public let url: String?
    public let icon: String?
    public let isBottomBar: Bool?
    public let submenus: [MenuItem]?

    public init(
        name: String,
        title: String? = nil,
        url: String? = nil,
        icon: String? = nil,
        isBottomBar: Bool? = nil,
        submenus: [MenuItem]? = nil
    ) {
        self.name = name
        self.title = title
        self.url = url
        self.icon = icon
        self.isBottomBar = isBottomBar
        self.submenus = submenus
    }
}

public struct MenuDocument: Codable, Sendable, Equatable {
    public let bottomScreens: [MenuItem]?
    public let mobile: [MenuItem]?
    public let mobileKids: [MenuItem]?
    public let kids: [MenuItem]?

    public init(
        bottomScreens: [MenuItem]? = nil,
        mobile: [MenuItem]? = nil,
        mobileKids: [MenuItem]? = nil,
        kids: [MenuItem]? = nil
    ) {
        self.bottomScreens = bottomScreens
        self.mobile = mobile
        self.mobileKids = mobileKids
        self.kids = kids
    }

    public func effectiveTabs(isKids: Bool) -> [MenuItem] {
        let base = isKids ? (mobileKids ?? kids ?? bottomScreens) : (bottomScreens ?? mobile)
        return base ?? [
            MenuItem(name: "SECTIONS", title: "Home", isBottomBar: true),
            MenuItem(name: "LIVE_TV", title: "Live TV", isBottomBar: true),
            MenuItem(name: "CATALOG", title: "Catalog", isBottomBar: true),
            MenuItem(name: "SEARCH", title: "Search", isBottomBar: true),
            MenuItem(name: "MY_LIST", title: "My List", isBottomBar: true)
        ]
    }
}

public struct LoginResponse: Codable, Sendable {
    public let accessToken: String?
    public let refreshToken: String?
    public let token: String?
    public let internalToken: String?
    public let ttl: TimeInterval?

    public init(
        accessToken: String? = nil,
        refreshToken: String? = nil,
        token: String? = nil,
        internalToken: String? = nil,
        ttl: TimeInterval? = nil
    ) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.token = token
        self.internalToken = internalToken
        self.ttl = ttl
    }
}

/// Companion QR + 6-digit OTC device pairing payload for Apple TV (`/devices/otc`).
public struct DevicePairingSession: Codable, Sendable, Equatable {
    public let code: String
    public let verificationUrl: String
    public let expiresAt: Date

    public init(code: String, verificationUrl: String, expiresAt: Date) {
        self.code = code
        self.verificationUrl = verificationUrl
        self.expiresAt = expiresAt
    }
}
