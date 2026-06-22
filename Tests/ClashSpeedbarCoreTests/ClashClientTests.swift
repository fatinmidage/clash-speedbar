import Foundation
import Testing
@testable import ClashSpeedbarCore

private final class StubHTTPClient: HTTPClient {
    var response: HTTPResponse
    var requests: [URLRequest] = []

    init(response: HTTPResponse) {
        self.response = response
    }

    func data(for request: URLRequest) async throws -> HTTPResponse {
        requests.append(request)
        return response
    }
}

@Test func makeCurrentNodeRequestEncodesGroupNameAndAddsAuthorization() throws {
    let client = ClashClient(
        config: ClashConfig(
            controllerURL: try #require(URL(string: "http://127.0.0.1:9097")),
            secret: "secret-token"
        ),
        httpClient: StubHTTPClient(response: HTTPResponse(statusCode: 200, data: Data()))
    )

    let request = try client.makeCurrentNodeRequest(in: "🚀 节点选择")

    #expect(request.url?.absoluteString == "http://127.0.0.1:9097/proxies/%F0%9F%9A%80%20%E8%8A%82%E7%82%B9%E9%80%89%E6%8B%A9")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer secret-token")
}

@Test func makeDelayRequestEncodesProxyNameAndQueryWithoutAuthorizationWhenSecretIsMissing() throws {
    let client = ClashClient(
        config: ClashConfig(
            controllerURL: try #require(URL(string: "http://127.0.0.1:9097")),
            secret: nil
        ),
        httpClient: StubHTTPClient(response: HTTPResponse(statusCode: 200, data: Data()))
    )

    let request = try client.makeDelayRequest(
        proxyName: "JP 01",
        timeout: 5000,
        testURL: try #require(URL(string: "https://www.gstatic.com/generate_204"))
    )

    #expect(request.url?.absoluteString.contains("/proxies/JP%2001/delay") == true)
    #expect(request.url?.query?.contains("timeout=5000") == true)
    #expect(request.url?.query?.contains("url=https://www.gstatic.com/generate_204") == true)
    #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
}

@Test func makeDelayRequestKeepsAmpersandInsideTestURLQueryValue() throws {
    let client = ClashClient(
        config: ClashConfig(
            controllerURL: try #require(URL(string: "http://127.0.0.1:9097")),
            secret: nil
        ),
        httpClient: StubHTTPClient(response: HTTPResponse(statusCode: 200, data: Data()))
    )

    let request = try client.makeDelayRequest(
        proxyName: "JP 01",
        timeout: 5000,
        testURL: try #require(URL(string: "https://example.com/check?a=1&b=2"))
    )
    let requestURL = try #require(request.url)
    let queryItems = try #require(
        URLComponents(url: requestURL, resolvingAgainstBaseURL: false)?.queryItems
    )

    #expect(queryItems.count == 2)
    #expect(queryItems[0].name == "timeout")
    #expect(queryItems[0].value == "5000")
    #expect(queryItems[1].name == "url")
    #expect(queryItems[1].value == "https://example.com/check?a=1&b=2")
}

@Test func currentNodeReadsNowValue() async throws {
    let httpClient = StubHTTPClient(
        response: HTTPResponse(
            statusCode: 200,
            data: try #require(#"{"now":"JP 01"}"#.data(using: .utf8))
        )
    )
    let client = ClashClient(
        config: ClashConfig(
            controllerURL: try #require(URL(string: "http://127.0.0.1:9097")),
            secret: nil
        ),
        httpClient: httpClient
    )

    let node = try await client.currentNode(in: "🚀 节点选择")

    #expect(node == "JP 01")
}

@Test func delayReadsDelayValue() async throws {
    let httpClient = StubHTTPClient(
        response: HTTPResponse(
            statusCode: 200,
            data: try #require(#"{"delay":86}"#.data(using: .utf8))
        )
    )
    let client = ClashClient(
        config: ClashConfig(
            controllerURL: try #require(URL(string: "http://127.0.0.1:9097")),
            secret: nil
        ),
        httpClient: httpClient
    )

    let delay = try await client.delay(
        for: "JP 01",
        timeout: 5000,
        testURL: try #require(URL(string: "https://www.gstatic.com/generate_204"))
    )

    #expect(delay == 86)
}

@Test func mapsUnauthorizedStatusCodes() async throws {
    for statusCode in [401, 403] {
        let client = ClashClient(
            config: ClashConfig(
                controllerURL: try #require(URL(string: "http://127.0.0.1:9097")),
                secret: nil
            ),
            httpClient: StubHTTPClient(response: HTTPResponse(statusCode: statusCode, data: Data()))
        )

        do {
            _ = try await client.currentNode(in: "🚀 节点选择")
            Issue.record("Expected unauthorized for status \(statusCode)")
        } catch let error as ClashAPIError {
            #expect(error == .unauthorized)
        } catch {
            Issue.record("Unexpected error for status \(statusCode): \(error)")
        }
    }
}
