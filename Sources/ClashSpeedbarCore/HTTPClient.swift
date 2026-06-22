import Foundation

struct HTTPResponse {
    let statusCode: Int
    let data: Data
}

protocol HTTPClient {
    func data(for request: URLRequest) async throws -> HTTPResponse
}

struct URLSessionHTTPClient: HTTPClient {
    func data(for request: URLRequest) async throws -> HTTPResponse {
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ClashAPIError.invalidResponse
        }

        return HTTPResponse(statusCode: httpResponse.statusCode, data: data)
    }
}
