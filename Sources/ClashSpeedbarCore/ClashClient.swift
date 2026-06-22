import Foundation

enum ClashAPIError: Error, Equatable {
    case invalidURL
    case invalidResponse
    case unauthorized
    case notFound
    case missingCurrentNode
}

protocol ClashClientProtocol {
    func currentNode(in groupName: String) async throws -> String
    func delay(for proxyName: String, timeout: Int, testURL: URL) async throws -> Int
}

struct ClashClient: ClashClientProtocol {
    let config: ClashConfig
    let httpClient: HTTPClient
    let decoder: JSONDecoder

    init(
        config: ClashConfig,
        httpClient: HTTPClient = URLSessionHTTPClient(),
        decoder: JSONDecoder = JSONDecoder()
    ) {
        self.config = config
        self.httpClient = httpClient
        self.decoder = decoder
    }

    func makeCurrentNodeRequest(in groupName: String) throws -> URLRequest {
        let path = "/proxies/\(Self.encodePathSegment(groupName))"
        return try makeRequest(path: path)
    }

    func makeDelayRequest(proxyName: String, timeout: Int, testURL: URL) throws -> URLRequest {
        let path = "/proxies/\(Self.encodePathSegment(proxyName))/delay"
        return try makeRequest(
            path: path,
            queryItems: [
                URLQueryItem(name: "timeout", value: String(timeout)),
                URLQueryItem(name: "url", value: testURL.absoluteString)
            ]
        )
    }

    func currentNode(in groupName: String) async throws -> String {
        let request = try makeCurrentNodeRequest(in: groupName)
        let data = try await data(for: request)
        let response = try decoder.decode(CurrentNodeResponse.self, from: data)

        guard let node = response.now, !node.isEmpty else {
            throw ClashAPIError.missingCurrentNode
        }

        return node
    }

    func delay(for proxyName: String, timeout: Int, testURL: URL) async throws -> Int {
        let request = try makeDelayRequest(proxyName: proxyName, timeout: timeout, testURL: testURL)
        let data = try await data(for: request)
        return try decoder.decode(DelayResponse.self, from: data).delay
    }

    private func makeRequest(path: String, queryItems: [URLQueryItem] = []) throws -> URLRequest {
        guard var components = URLComponents(url: config.controllerURL, resolvingAgainstBaseURL: false) else {
            throw ClashAPIError.invalidURL
        }

        let basePath = components.percentEncodedPath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        components.percentEncodedPath = basePath.isEmpty ? path : "/\(basePath)\(path)"
        components.queryItems = queryItems.isEmpty ? nil : queryItems

        guard let url = components.url else {
            throw ClashAPIError.invalidURL
        }

        var request = URLRequest(url: url)
        if let secret = config.secret {
            request.setValue("Bearer \(secret)", forHTTPHeaderField: "Authorization")
        }

        return request
    }

    private func data(for request: URLRequest) async throws -> Data {
        let response = try await httpClient.data(for: request)

        switch response.statusCode {
        case 200..<300:
            return response.data
        case 401, 403:
            throw ClashAPIError.unauthorized
        case 404:
            throw ClashAPIError.notFound
        default:
            throw ClashAPIError.invalidResponse
        }
    }

    private static func encodePathSegment(_ segment: String) -> String {
        segment.utf8.map { byte in
            if isUnreserved(byte) {
                return String(UnicodeScalar(byte))
            }

            return String(format: "%%%02X", byte)
        }.joined()
    }

    private static func isUnreserved(_ byte: UInt8) -> Bool {
        (byte >= 65 && byte <= 90)
            || (byte >= 97 && byte <= 122)
            || (byte >= 48 && byte <= 57)
            || byte == 45
            || byte == 46
            || byte == 95
            || byte == 126
    }
}

private struct CurrentNodeResponse: Decodable {
    let now: String?
}

private struct DelayResponse: Decodable {
    let delay: Int
}
