import Foundation
import Testing
@testable import ClashSpeedbarCore

@Test func refreshReturnsFormattedDelayForCurrentNode() async throws {
    let client = StubClashClient(node: "🇯🇵 JP 01", delay: 86)
    let service = RefreshService(
        configReader: StubConfigReader(result: .success(testConfig)),
        clientFactory: StubClientFactory(client: client),
        formatter: StatusFormatter(),
        groupName: "🚀 节点选择",
        timeoutMilliseconds: 5000,
        testURL: try #require(URL(string: "https://www.gstatic.com/generate_204"))
    )

    let status = await service.refresh()

    #expect(status == MenuStatus(title: "JP 86ms", color: .green))
    #expect(client.requestedGroupName == "🚀 节点选择")
    #expect(client.requestedProxyName == "🇯🇵 JP 01")
    #expect(client.requestedTimeout == 5000)
}

@Test func missingConfigMapsToNoConfig() async {
    let service = RefreshService(
        configReader: StubConfigReader(
            result: .failure(ConfigError.missingConfigFile(URL(fileURLWithPath: "/missing")))
        ),
        clientFactory: StubClientFactory(client: StubClashClient(node: "JP 01", delay: 86)),
        formatter: StatusFormatter()
    )

    let status = await service.refresh()

    #expect(status == MenuStatus(title: "No config", color: .red))
}

@Test func unauthorizedMapsToAuthError() async {
    let client = StubClashClient(nodeError: ClashAPIError.unauthorized)
    let service = RefreshService(
        configReader: StubConfigReader(result: .success(testConfig)),
        clientFactory: StubClientFactory(client: client),
        formatter: StatusFormatter()
    )

    let status = await service.refresh()

    #expect(status == MenuStatus(title: "Auth error", color: .red))
}

@Test func delayTimeoutKeepsNodeName() async {
    let client = StubClashClient(node: "JP 01", delayError: URLError(.timedOut))
    let service = RefreshService(
        configReader: StubConfigReader(result: .success(testConfig)),
        clientFactory: StubClientFactory(client: client),
        formatter: StatusFormatter()
    )

    let status = await service.refresh()

    #expect(status == MenuStatus(title: "JP timeout", color: .red))
}

@Test func connectionFailureMapsToClashOff() async {
    let client = StubClashClient(nodeError: URLError(.cannotConnectToHost))
    let service = RefreshService(
        configReader: StubConfigReader(result: .success(testConfig)),
        clientFactory: StubClientFactory(client: client),
        formatter: StatusFormatter()
    )

    let status = await service.refresh()

    #expect(status == MenuStatus(title: "Clash off", color: .red))
}

private let testConfig = ClashConfig(
    controllerURL: URL(string: "http://127.0.0.1:9097")!,
    secret: "secret-token"
)

private struct StubConfigReader: ClashConfigReading {
    let result: Result<ClashConfig, Error>

    func readDefaultConfig() throws -> ClashConfig {
        try result.get()
    }
}

private final class StubClashClient: ClashClientProtocol {
    private let node: String
    private let delay: Int
    private let nodeError: Error?
    private let delayError: Error?

    var requestedGroupName: String?
    var requestedProxyName: String?
    var requestedTimeout: Int?

    init(
        node: String = "JP 01",
        delay: Int = 86,
        nodeError: Error? = nil,
        delayError: Error? = nil
    ) {
        self.node = node
        self.delay = delay
        self.nodeError = nodeError
        self.delayError = delayError
    }

    func currentNode(in groupName: String) async throws -> String {
        requestedGroupName = groupName

        if let nodeError {
            throw nodeError
        }

        return node
    }

    func delay(for proxyName: String, timeout: Int, testURL: URL) async throws -> Int {
        requestedProxyName = proxyName
        requestedTimeout = timeout

        if let delayError {
            throw delayError
        }

        return delay
    }
}

private struct StubClientFactory: ClashClientMaking {
    let client: ClashClientProtocol

    func makeClient(config: ClashConfig) -> ClashClientProtocol {
        client
    }
}
