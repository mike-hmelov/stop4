#if canImport(AVFoundation)
import AVFoundation
import Foundation
import Go3Models
import Go3Networking

/// Standard Apple FairPlay Streaming (`AVContentKeySessionDelegate`) for Go3 HLS/HEVC protected streams.
public final class FairPlayKeyManager: NSObject, AVContentKeySessionDelegate, @unchecked Sendable {
    private let drmConfig: DrmConfig
    private let transport: any HTTPTransport
    private let headerBuilder: HeaderBuilder
    private let profileUID: String?
    private let queue = DispatchQueue(label: "lv.tv3.go3.fairplay")
    private var keySession: AVContentKeySession?
    private var cachedCertificate: Data?

    public var onDrmError: (@Sendable (ErrorCode) -> Void)?

    public init(
        drmConfig: DrmConfig,
        transport: any HTTPTransport = URLSessionHTTPTransport(),
        headerBuilder: HeaderBuilder,
        profileUID: String?
    ) {
        self.drmConfig = drmConfig
        self.transport = transport
        self.headerBuilder = headerBuilder
        self.profileUID = profileUID
        super.init()
    }

    public func attach(to asset: AVURLAsset) {
        let session = AVContentKeySession(keySystem: .fairPlayStreaming)
        session.setDelegate(self, queue: queue)
        session.addContentKeyRecipient(asset)
        self.keySession = session
    }

    public func contentKeySession(_ session: AVContentKeySession, didProvide keyRequest: AVContentKeyRequest) {
        Task {
            do {
                let certificate = try await loadApplicationCertificate()
                let contentIDData = extractAssetIDData(from: keyRequest.identifier)
                let spcData = try await keyRequest.makeStreamingContentKeyRequestData(
                    forApp: certificate,
                    contentIdentifier: contentIDData,
                    options: [AVContentKeyRequestProtocolVersionsKey: [1]]
                )
                let ckcData = try await fetchCKC(spcData: spcData, keyIdentifier: keyRequest.identifier)
                let response = AVContentKeyResponse(fairPlayStreamingKeyResponseData: ckcData)
                keyRequest.processContentKeyResponse(response)
            } catch {
                keyRequest.processContentKeyResponseError(error)
                onDrmError?(.playerLoadLicenseFailed)
            }
        }
    }

    public func contentKeySession(_ session: AVContentKeySession, didProvideRenewingContentKeyRequest keyRequest: AVContentKeyRequest) {
        contentKeySession(session, didProvide: keyRequest)
    }

    private func loadApplicationCertificate() async throws -> Data {
        if let cachedCertificate {
            return cachedCertificate
        }
        guard let certURLString = drmConfig.certificateUrl, let certURL = URL(string: certURLString) else {
            throw ErrorCode.drmRequirementsNotMet
        }
        var request = URLRequest(url: certURL)
        request.httpMethod = "GET"
        let response = try await transport.send(request)
        guard (200..<300).contains(response.statusCode), !response.data.isEmpty else {
            throw ErrorCode.playerLoadLicenseFailed
        }
        cachedCertificate = response.data
        return response.data
    }

    private func fetchCKC(spcData: Data, keyIdentifier: Any?) async throws -> Data {
        guard let licenseURL = URL(string: drmConfig.licenseUrl) else {
            throw ErrorCode.playerLoadLicenseFailed
        }
        var req = URLRequest(url: licenseURL)
        req.httpMethod = "POST"
        for (k, v) in headerBuilder.buildHeaders(profileUID: profileUID) {
            req.setValue(v, forHTTPHeaderField: k)
        }
        req.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        req.httpBody = spcData

        let response = try await transport.send(req)
        guard (200..<300).contains(response.statusCode), !response.data.isEmpty else {
            throw ErrorCode.playerLoadLicenseFailed
        }
        return response.data
    }

    private func extractAssetIDData(from identifier: Any?) -> Data? {
        if let str = identifier as? String {
            let cleaned = str.replacingOccurrences(of: "skd://", with: "")
            return Data(cleaned.utf8)
        }
        if let url = identifier as? URL {
            let cleaned = url.absoluteString.replacingOccurrences(of: "skd://", with: "")
            return Data(cleaned.utf8)
        }
        return nil
    }
}
#endif
