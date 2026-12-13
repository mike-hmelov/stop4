import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Go3Core
import Go3Models

public struct HTTPResponseData: Sendable {
    public let data: Data
    public let statusCode: Int
    public let headers: [String: String]
    public let url: URL?

    public init(data: Data, statusCode: Int, headers: [String: String] = [:], url: URL? = nil) {
        self.data = data
        self.statusCode = statusCode
        self.headers = headers
        self.url = url
    }
}

public protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> HTTPResponseData
}

public final class URLSessionHTTPTransport: HTTPTransport, @unchecked Sendable {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func send(_ request: URLRequest) async throws -> HTTPResponseData {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw Go3APIError(statusCode: -1, code: .technicalError, message: "Non-HTTP response")
        }
        var headers: [String: String] = [:]
        for (k, v) in http.allHeaderFields {
            if let ks = k as? String, let vs = v as? String {
                headers[ks] = vs
            }
        }
        return HTTPResponseData(data: data, statusCode: http.statusCode, headers: headers, url: http.url)
    }
}

public struct BackendErrorEnvelope: Codable, Sendable {
    public let code: String?
    public let message: String?
}

public struct Go3APIError: Error, Sendable, Equatable {
    public let statusCode: Int
    public let code: ErrorCode
    public let message: String?

    public init(statusCode: Int, code: ErrorCode, message: String? = nil) {
        self.statusCode = statusCode
        self.code = code
        self.message = message
    }
}

public enum HTTPMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case delete = "DELETE"
    case patch = "PATCH"
}

/// Core REST adapter replicating `@redge-media/sdk` `ApiAdapter` + `mod_1200` Axios interceptors.
public actor Go3APIClient: SessionRefreshTransport {
    public let environment: Go3Environment
    public let sessionActor: SessionActor
    private let transport: any HTTPTransport
    private let headerBuilder: HeaderBuilder
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    private var currentLanguage: String = "lv"
    private var activeProfileUID: String?
    private var currentTenant: String

    public init(
        environment: Go3Environment = .productionLV,
        sessionActor: SessionActor,
        transport: any HTTPTransport = URLSessionHTTPTransport(),
        headerBuilder: HeaderBuilder
    ) {
        self.environment = environment
        self.sessionActor = sessionActor
        self.transport = transport
        self.headerBuilder = headerBuilder
        self.currentTenant = environment.defaultTenant

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc
    }

    public func configureSessionTransport() async {
        await sessionActor.setTransport(self)
    }

    public func setLanguage(_ lang: String) {
        currentLanguage = lang
    }

    public func setProfileUID(_ uid: String?) {
        activeProfileUID = uid
    }

    public func setTenant(_ tenant: String) {
        currentTenant = tenant
    }

    public func request<Response: Decodable & Sendable>(
        _ method: HTTPMethod,
        path: String,
        queryItems: [URLQueryItem] = [],
        body: (any Encodable & Sendable)? = nil,
        extraHeaders: [String: String] = [:],
        skipAuthInterceptor: Bool = false
    ) async throws -> Response {
        let data = try await sendRaw(
            method,
            path: path,
            queryItems: queryItems,
            bodyData: try encodeOptionalBody(body),
            extraHeaders: extraHeaders,
            skipAuthInterceptor: skipAuthInterceptor,
            retryCount: 0
        )

        if Response.self == EmptyResponse.self, let empty = EmptyResponse() as? Response {
            return empty
        }
        return try decoder.decode(Response.self, from: data)
    }

    public func sendVoid(
        _ method: HTTPMethod,
        path: String,
        queryItems: [URLQueryItem] = [],
        body: (any Encodable & Sendable)? = nil,
        extraHeaders: [String: String] = [:]
    ) async throws {
        _ = try await sendRaw(
            method,
            path: path,
            queryItems: queryItems,
            bodyData: try encodeOptionalBody(body),
            extraHeaders: extraHeaders,
            skipAuthInterceptor: false,
            retryCount: 0
        )
    }

    private func encodeOptionalBody(_ body: (any Encodable & Sendable)?) throws -> Data? {
        guard let body else { return nil }
        return try encoder.encode(AnyEncodable(body))
    }

    private func buildURL(path: String, extraQuery: [URLQueryItem]) throws -> URL {
        let base: URL
        if path.hasPrefix("http://") || path.hasPrefix("https://") {
            guard let absolute = URL(string: path) else {
                throw Go3APIError(statusCode: -1, code: .technicalError, message: "Invalid URL: \(path)")
            }
            base = absolute
        } else {
            let trimmed = path.hasPrefix("/api/") ? String(path.dropFirst(5)) : path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            base = environment.baseURL.appendingPathComponent(trimmed)
        }

        guard var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            throw Go3APIError(statusCode: -1, code: .technicalError, message: "URLComponents failure")
        }

        var items = components.queryItems ?? []
        if !items.contains(where: { $0.name == "tenant" }) {
            items.append(URLQueryItem(name: "tenant", value: currentTenant))
        }
        if !items.contains(where: { $0.name == "lang" }) {
            items.append(URLQueryItem(name: "lang", value: currentLanguage))
        }
        items.append(contentsOf: extraQuery)
        components.queryItems = items

        guard let finalURL = components.url else {
            throw Go3APIError(statusCode: -1, code: .technicalError, message: "Failed assembling final URL")
        }
        return finalURL
    }

    private func sendRaw(
        _ method: HTTPMethod,
        path: String,
        queryItems: [URLQueryItem],
        bodyData: Data?,
        extraHeaders: [String: String],
        skipAuthInterceptor: Bool,
        retryCount: Int
    ) async throws -> Data {
        let url = try buildURL(path: path, extraQuery: queryItems)
        var req = URLRequest(url: url)
        req.httpMethod = method.rawValue
        req.httpBody = bodyData

        let defaultHeaders = headerBuilder.buildHeaders(profileUID: activeProfileUID)
        for (k, v) in defaultHeaders {
            req.setValue(v, forHTTPHeaderField: k)
        }
        for (k, v) in extraHeaders {
            req.setValue(v, forHTTPHeaderField: k)
        }

        if !skipAuthInterceptor {
            req = try await sessionActor.prepareRequest(req)
        }

        let response = try await transport.send(req)
        await sessionActor.rotateFrom(responseHeaders: response.headers, url: response.url ?? url)

        if (200..<300).contains(response.statusCode) {
            return response.data
        }

        let parsedEnvelope = try? decoder.decode(BackendErrorEnvelope.self, from: response.data)
        let mappedCode = parsedEnvelope?.code.flatMap(ErrorCode.init(rawValue:))
            ?? (response.statusCode == 401 ? .authenticationRequired : .technicalError)

        if !skipAuthInterceptor {
            let decision = await sessionActor.recover(
                statusCode: response.statusCode,
                requestURL: url,
                errorCode: mappedCode,
                retryCount: retryCount
            )
            if decision == .retry {
                return try await sendRaw(
                    method,
                    path: path,
                    queryItems: queryItems,
                    bodyData: bodyData,
                    extraHeaders: extraHeaders,
                    skipAuthInterceptor: false,
                    retryCount: retryCount + 1
                )
            }
        }

        throw Go3APIError(statusCode: response.statusCode, code: mappedCode, message: parsedEnvelope?.message)
    }

    // MARK: - SessionRefreshTransport

    public func refreshJWT(refreshToken: String?, deviceUID: String) async throws -> SessionTokens {
        struct RefreshBody: Encodable, Sendable {
            let refreshToken: String?
        }

        let headers = [
            HeaderType.deviceUid: deviceUID,
            HeaderType.legacyDeviceUid: deviceUID
        ]
        let response: LoginResponse = try await request(
            .post,
            path: "refresh",
            body: RefreshBody(refreshToken: refreshToken),
            extraHeaders: headers,
            skipAuthInterceptor: true
        )
        guard let token = response.accessToken ?? response.token, !token.isEmpty else {
            throw ErrorCode.authenticationRequired
        }
        return SessionTokens(token: token, refreshToken: response.refreshToken ?? refreshToken, type: .jwt)
    }

    public func keepAliveHttpSession() async throws -> (statusCode: Int, ttlSeconds: TimeInterval?) {
        let url = try buildURL(path: "subscribers/httpsession", extraQuery: [])
        var req = URLRequest(url: url)
        req.httpMethod = HTTPMethod.put.rawValue
        for (k, v) in headerBuilder.buildHeaders(profileUID: activeProfileUID) {
            req.setValue(v, forHTTPHeaderField: k)
        }
        req = try await sessionActor.prepareRequest(req)
        let response = try await transport.send(req)
        await sessionActor.rotateFrom(responseHeaders: response.headers, url: response.url ?? url)

        struct KeepaliveDTO: Decodable { let ttl: TimeInterval? }
        let ttl = (try? decoder.decode(KeepaliveDTO.self, from: response.data))?.ttl
        return (response.statusCode, ttl)
    }
}

public struct EmptyResponse: Codable, Sendable {}

private struct AnyEncodable: Encodable, @unchecked Sendable {
    private let encodeImpl: (Encoder) throws -> Void

    init(_ wrapped: any Encodable) {
        self.encodeImpl = { encoder in
            try wrapped.encode(to: encoder)
        }
    }

    func encode(to encoder: Encoder) throws {
        try encodeImpl(encoder)
    }
}
