# Clash Speedbar Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a native macOS menu bar app that reads Clash Verge Rev config, measures the current `🚀 节点选择` node delay, and shows compact colored text like `JP 86ms`.

**Architecture:** Use a Swift Package with a testable `ClashSpeedbarCore` library and a small AppKit executable target. Core owns config parsing, Clash API calls, status formatting, and refresh orchestration; AppKit only owns the status item, menu, timer, and quit action.

**Tech Stack:** Swift Package Manager, Swift, Foundation, Swift Testing, AppKit, Clash REST API.

**Local toolchain note:** This machine's Command Line Tools installation cannot run `/Library/Developer/CommandLineTools/usr/bin/swift-package` directly because its rpath does not include SwiftPM frameworks that are present under `/Library/Developer/CommandLineTools/usr/lib/swift/pm`. It also does not provide XCTest. Use Swift Testing for unit tests. Until Command Line Tools is repaired, validate with a copied `swift-test`/`swift-build` plus explicit `DYLD_*` paths instead of plain `swift test`.

---

## File Structure

| Path | Purpose |
|---|---|
| `Package.swift` | Swift Package manifest with one core library, one executable, and one test target |
| `Sources/ClashSpeedbarCore/AppConstants.swift` | Fixed first-version defaults: group name, refresh interval, timeout, test URL |
| `Sources/ClashSpeedbarCore/ClashConfigReader.swift` | Parse Clash Verge Rev config and load default config path |
| `Sources/ClashSpeedbarCore/HTTPClient.swift` | Small HTTP abstraction over `URLSession` for testable API calls |
| `Sources/ClashSpeedbarCore/ClashClient.swift` | Build Clash API requests, read current node, measure delay |
| `Sources/ClashSpeedbarCore/StatusFormatter.swift` | Convert node names and delay results into menu text and semantic color |
| `Sources/ClashSpeedbarCore/RefreshService.swift` | One refresh pass: read config, call API, map errors to menu status |
| `Sources/ClashSpeedbar/main.swift` | AppKit process entry point |
| `Sources/ClashSpeedbar/AppDelegate.swift` | Create and keep the menu bar controller alive |
| `Sources/ClashSpeedbar/MenuBarController.swift` | Own `NSStatusItem`, menu items, timer, and UI updates |
| `Tests/ClashSpeedbarCoreTests/*Tests.swift` | Unit tests for all non-UI behavior |

## Task 1: Scaffold Swift Package

**Files:**
- Create: `Package.swift`
- Create: `Sources/ClashSpeedbarCore/ClashSpeedbarCore.swift`
- Create: `Sources/ClashSpeedbar/main.swift`
- Create: `Tests/ClashSpeedbarCoreTests/ClashSpeedbarCoreTests.swift`

- [ ] **Step 1: Create package manifest**

Write `Package.swift`:

```swift
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ClashSpeedbar",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "ClashSpeedbar", targets: ["ClashSpeedbar"])
    ],
    targets: [
        .target(name: "ClashSpeedbarCore"),
        .executableTarget(
            name: "ClashSpeedbar",
            dependencies: ["ClashSpeedbarCore"]
        ),
        .testTarget(
            name: "ClashSpeedbarCoreTests",
            dependencies: ["ClashSpeedbarCore"]
        )
    ]
)
```

- [ ] **Step 2: Add a minimal core module marker**

Write `Sources/ClashSpeedbarCore/ClashSpeedbarCore.swift`:

```swift
public enum ClashSpeedbarCore {
    public static let moduleName = "ClashSpeedbarCore"
}
```

- [ ] **Step 3: Add a temporary executable entry point**

Write `Sources/ClashSpeedbar/main.swift`:

```swift
import Foundation
import ClashSpeedbarCore

print("Starting \(ClashSpeedbarCore.moduleName)")
```

- [ ] **Step 4: Add a smoke test**

Write `Tests/ClashSpeedbarCoreTests/ClashSpeedbarCoreTests.swift`:

```swift
import XCTest
@testable import ClashSpeedbarCore

final class ClashSpeedbarCoreTests: XCTestCase {
    func testCoreModuleLoads() {
        XCTAssertEqual(ClashSpeedbarCore.moduleName, "ClashSpeedbarCore")
    }
}
```

- [ ] **Step 5: Run the scaffold test**

Run:

```bash
swift test
```

Expected: test suite passes with `testCoreModuleLoads`.

- [ ] **Step 6: Commit scaffold**

Run:

```bash
git add Package.swift Sources Tests
git commit -m "chore: scaffold swift package"
```

## Task 2: Parse Clash Verge Rev Config

**Files:**
- Create: `Sources/ClashSpeedbarCore/ClashConfigReader.swift`
- Create: `Tests/ClashSpeedbarCoreTests/ClashConfigReaderTests.swift`
- Modify: `Sources/ClashSpeedbarCore/ClashSpeedbarCore.swift`

- [ ] **Step 1: Write failing config parser tests**

Write `Tests/ClashSpeedbarCoreTests/ClashConfigReaderTests.swift`:

```swift
import XCTest
@testable import ClashSpeedbarCore

final class ClashConfigReaderTests: XCTestCase {
    func testParsesExternalControllerAndSecret() throws {
        let yaml = """
        mixed-port: 7897
        external-controller: 127.0.0.1:9097
        secret: test-token
        """

        let config = try ClashConfigReader().parse(yaml)

        XCTAssertEqual(config.controllerURL.absoluteString, "http://127.0.0.1:9097")
        XCTAssertEqual(config.secret, "test-token")
    }

    func testParsesControllerWithoutSecret() throws {
        let yaml = """
        mixed-port: 7897
        external-controller: http://127.0.0.1:9097
        secret:
        """

        let config = try ClashConfigReader().parse(yaml)

        XCTAssertEqual(config.controllerURL.absoluteString, "http://127.0.0.1:9097")
        XCTAssertNil(config.secret)
    }

    func testSupportsControllerWrittenAsPortOnly() throws {
        let yaml = """
        external-controller: :9097
        """

        let config = try ClashConfigReader().parse(yaml)

        XCTAssertEqual(config.controllerURL.absoluteString, "http://127.0.0.1:9097")
    }

    func testThrowsWhenExternalControllerIsMissing() {
        let yaml = """
        mixed-port: 7897
        secret: test-token
        """

        XCTAssertThrowsError(try ClashConfigReader().parse(yaml)) { error in
            XCTAssertEqual(error as? ConfigError, .missingExternalController)
        }
    }
}
```

- [ ] **Step 2: Run tests and verify they fail for missing symbols**

Run:

```bash
swift test --filter ClashConfigReaderTests
```

Expected: FAIL because `ClashConfigReader`, `ClashConfig`, and `ConfigError` are not defined.

- [ ] **Step 3: Implement the config reader**

Write `Sources/ClashSpeedbarCore/ClashConfigReader.swift`:

```swift
import Foundation

public struct ClashConfig: Equatable {
    public let controllerURL: URL
    public let secret: String?

    public init(controllerURL: URL, secret: String?) {
        self.controllerURL = controllerURL
        self.secret = secret
    }
}

public enum ConfigError: Error, Equatable {
    case missingConfigFile(URL)
    case unreadableConfig(URL)
    case missingExternalController
    case invalidExternalController(String)
}

public protocol ClashConfigReading {
    func readDefaultConfig() throws -> ClashConfig
}

public struct ClashConfigReader: ClashConfigReading {
    public let configURL: URL

    public init(configURL: URL = ClashConfigReader.defaultConfigURL()) {
        self.configURL = configURL
    }

    public static func defaultConfigURL(
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> URL {
        homeDirectory
            .appendingPathComponent("Library/Application Support/io.github.clash-verge-rev.clash-verge-rev")
            .appendingPathComponent("config.yaml")
    }

    public func readDefaultConfig() throws -> ClashConfig {
        guard FileManager.default.fileExists(atPath: configURL.path) else {
            throw ConfigError.missingConfigFile(configURL)
        }

        guard let contents = try? String(contentsOf: configURL, encoding: .utf8) else {
            throw ConfigError.unreadableConfig(configURL)
        }

        return try parse(contents)
    }

    public func parse(_ yaml: String) throws -> ClashConfig {
        guard let controller = scalarValue(for: "external-controller", in: yaml) else {
            throw ConfigError.missingExternalController
        }

        let controllerURL = try normalizeControllerURL(controller)
        let secret = scalarValue(for: "secret", in: yaml)

        return ClashConfig(controllerURL: controllerURL, secret: secret)
    }

    private func scalarValue(for key: String, in yaml: String) -> String? {
        for rawLine in yaml.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty, !line.hasPrefix("#") else {
                continue
            }

            let parts = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2 else {
                continue
            }

            let foundKey = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
            guard foundKey == key else {
                continue
            }

            return cleanScalar(String(parts[1]))
        }

        return nil
    }

    private func cleanScalar(_ value: String) -> String? {
        var scalar = value.trimmingCharacters(in: .whitespacesAndNewlines)

        if scalar.count >= 2,
           let first = scalar.first,
           let last = scalar.last,
           (first == "\"" && last == "\"") || (first == "'" && last == "'") {
            scalar.removeFirst()
            scalar.removeLast()
        }

        return scalar.isEmpty ? nil : scalar
    }

    private func normalizeControllerURL(_ rawValue: String) throws -> URL {
        var value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)

        if value.hasPrefix(":") {
            value = "127.0.0.1\(value)"
        }

        if !value.contains("://") {
            value = "http://\(value)"
        }

        guard let url = URL(string: value), url.host != nil else {
            throw ConfigError.invalidExternalController(rawValue)
        }

        return url
    }
}
```

- [ ] **Step 4: Keep the module marker simple**

Leave `Sources/ClashSpeedbarCore/ClashSpeedbarCore.swift` as:

```swift
public enum ClashSpeedbarCore {
    public static let moduleName = "ClashSpeedbarCore"
}
```

- [ ] **Step 5: Run config tests**

Run:

```bash
swift test --filter ClashConfigReaderTests
```

Expected: PASS.

- [ ] **Step 6: Run all tests**

Run:

```bash
swift test
```

Expected: PASS.

- [ ] **Step 7: Commit config parser**

Run:

```bash
git add Sources/ClashSpeedbarCore Tests/ClashSpeedbarCoreTests
git commit -m "feat: read clash verge config"
```

## Task 3: Implement Clash API Client

**Files:**
- Create: `Sources/ClashSpeedbarCore/HTTPClient.swift`
- Create: `Sources/ClashSpeedbarCore/ClashClient.swift`
- Create: `Tests/ClashSpeedbarCoreTests/ClashClientTests.swift`

- [ ] **Step 1: Write failing API client tests**

Write `Tests/ClashSpeedbarCoreTests/ClashClientTests.swift`:

```swift
import Foundation
import XCTest
@testable import ClashSpeedbarCore

final class ClashClientTests: XCTestCase {
    func testCurrentNodeRequestEncodesGroupNameAndAddsAuthorization() throws {
        let client = ClashClient(
            config: ClashConfig(controllerURL: URL(string: "http://127.0.0.1:9097")!, secret: "secret-token"),
            httpClient: StubHTTPClient([])
        )

        let request = try client.makeCurrentNodeRequest(in: "🚀 节点选择")

        XCTAssertTrue(request.url!.absoluteString.contains("/proxies/%F0%9F%9A%80"))
        XCTAssertTrue(request.url!.absoluteString.contains("%E8%8A%82%E7%82%B9%E9%80%89%E6%8B%A9"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer secret-token")
    }

    func testDelayRequestContainsTimeoutAndTestURL() throws {
        let client = ClashClient(
            config: ClashConfig(controllerURL: URL(string: "http://127.0.0.1:9097")!, secret: nil),
            httpClient: StubHTTPClient([])
        )

        let request = try client.makeDelayRequest(
            proxyName: "JP 01",
            timeout: 5000,
            testURL: URL(string: "https://www.gstatic.com/generate_204")!
        )

        XCTAssertTrue(request.url!.absoluteString.contains("/proxies/JP%2001/delay"))
        XCTAssertTrue(request.url!.absoluteString.contains("timeout=5000"))
        XCTAssertTrue(request.url!.absoluteString.contains("url=https://www.gstatic.com/generate_204"))
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
    }

    func testReadsCurrentNodeFromProxyGroupResponse() async throws {
        let httpClient = StubHTTPClient([
            .success(HTTPResponse(statusCode: 200, data: #"{"now":"JP 01"}"#.data(using: .utf8)!))
        ])
        let client = ClashClient(
            config: ClashConfig(controllerURL: URL(string: "http://127.0.0.1:9097")!, secret: nil),
            httpClient: httpClient
        )

        let node = try await client.currentNode(in: "🚀 节点选择")

        XCTAssertEqual(node, "JP 01")
    }

    func testReadsDelayFromDelayResponse() async throws {
        let httpClient = StubHTTPClient([
            .success(HTTPResponse(statusCode: 200, data: #"{"delay":86}"#.data(using: .utf8)!))
        ])
        let client = ClashClient(
            config: ClashConfig(controllerURL: URL(string: "http://127.0.0.1:9097")!, secret: nil),
            httpClient: httpClient
        )

        let delay = try await client.delay(
            for: "JP 01",
            timeout: 5000,
            testURL: URL(string: "https://www.gstatic.com/generate_204")!
        )

        XCTAssertEqual(delay, 86)
    }

    func testUnauthorizedStatusMapsToAuthError() async {
        let httpClient = StubHTTPClient([
            .success(HTTPResponse(statusCode: 401, data: Data()))
        ])
        let client = ClashClient(
            config: ClashConfig(controllerURL: URL(string: "http://127.0.0.1:9097")!, secret: "wrong"),
            httpClient: httpClient
        )

        do {
            _ = try await client.currentNode(in: "🚀 节点选择")
            XCTFail("Expected unauthorized error")
        } catch {
            XCTAssertEqual(error as? ClashAPIError, .unauthorized)
        }
    }
}

private final class StubHTTPClient: HTTPClient {
    private var responses: [Result<HTTPResponse, Error>]

    init(_ responses: [Result<HTTPResponse, Error>]) {
        self.responses = responses
    }

    func data(for request: URLRequest) async throws -> HTTPResponse {
        guard !responses.isEmpty else {
            throw ClashAPIError.invalidResponse
        }

        return try responses.removeFirst().get()
    }
}
```

- [ ] **Step 2: Run tests and verify they fail for missing symbols**

Run:

```bash
swift test --filter ClashClientTests
```

Expected: FAIL because `HTTPClient`, `HTTPResponse`, `ClashClient`, and `ClashAPIError` are not defined.

- [ ] **Step 3: Add HTTP abstraction**

Write `Sources/ClashSpeedbarCore/HTTPClient.swift`:

```swift
import Foundation

public struct HTTPResponse: Equatable {
    public let statusCode: Int
    public let data: Data

    public init(statusCode: Int, data: Data) {
        self.statusCode = statusCode
        self.data = data
    }
}

public protocol HTTPClient {
    func data(for request: URLRequest) async throws -> HTTPResponse
}

public struct URLSessionHTTPClient: HTTPClient {
    public init() {}

    public func data(for request: URLRequest) async throws -> HTTPResponse {
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ClashAPIError.invalidResponse
        }

        return HTTPResponse(statusCode: httpResponse.statusCode, data: data)
    }
}
```

- [ ] **Step 4: Implement Clash client**

Write `Sources/ClashSpeedbarCore/ClashClient.swift`:

```swift
import Foundation

public enum ClashAPIError: Error, Equatable {
    case invalidURL
    case invalidResponse
    case unauthorized
    case notFound
    case missingCurrentNode
}

public protocol ClashClientProtocol {
    func currentNode(in groupName: String) async throws -> String
    func delay(for proxyName: String, timeout: Int, testURL: URL) async throws -> Int
}

public final class ClashClient: ClashClientProtocol {
    private let config: ClashConfig
    private let httpClient: HTTPClient
    private let decoder: JSONDecoder

    public init(
        config: ClashConfig,
        httpClient: HTTPClient = URLSessionHTTPClient(),
        decoder: JSONDecoder = JSONDecoder()
    ) {
        self.config = config
        self.httpClient = httpClient
        self.decoder = decoder
    }

    public func currentNode(in groupName: String) async throws -> String {
        let request = try makeCurrentNodeRequest(in: groupName)
        let response = try await httpClient.data(for: request)
        let data = try validatedData(from: response)
        let proxy = try decoder.decode(ProxyGroupResponse.self, from: data)

        guard let now = proxy.now, !now.isEmpty else {
            throw ClashAPIError.missingCurrentNode
        }

        return now
    }

    public func delay(for proxyName: String, timeout: Int, testURL: URL) async throws -> Int {
        let request = try makeDelayRequest(proxyName: proxyName, timeout: timeout, testURL: testURL)
        let response = try await httpClient.data(for: request)
        let data = try validatedData(from: response)
        let delay = try decoder.decode(DelayResponse.self, from: data)

        return delay.delay
    }

    func makeCurrentNodeRequest(in groupName: String) throws -> URLRequest {
        try makeRequest(encodedPath: "/proxies/\(encodePathSegment(groupName))")
    }

    func makeDelayRequest(proxyName: String, timeout: Int, testURL: URL) throws -> URLRequest {
        try makeRequest(
            encodedPath: "/proxies/\(encodePathSegment(proxyName))/delay",
            queryItems: [
                URLQueryItem(name: "timeout", value: String(timeout)),
                URLQueryItem(name: "url", value: testURL.absoluteString)
            ]
        )
    }

    private func makeRequest(
        encodedPath: String,
        queryItems: [URLQueryItem] = []
    ) throws -> URLRequest {
        guard var components = URLComponents(url: config.controllerURL, resolvingAgainstBaseURL: false) else {
            throw ClashAPIError.invalidURL
        }

        components.percentEncodedPath = encodedPath
        components.queryItems = queryItems.isEmpty ? nil : queryItems

        guard let url = components.url else {
            throw ClashAPIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        if let secret = config.secret, !secret.isEmpty {
            request.setValue("Bearer \(secret)", forHTTPHeaderField: "Authorization")
        }

        return request
    }

    private func encodePathSegment(_ segment: String) -> String {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return segment.addingPercentEncoding(withAllowedCharacters: allowed) ?? segment
    }

    private func validatedData(from response: HTTPResponse) throws -> Data {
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
}

private struct ProxyGroupResponse: Decodable {
    let now: String?
}

private struct DelayResponse: Decodable {
    let delay: Int
}
```

- [ ] **Step 5: Run API client tests**

Run:

```bash
swift test --filter ClashClientTests
```

Expected: PASS.

- [ ] **Step 6: Run all tests**

Run:

```bash
swift test
```

Expected: PASS.

- [ ] **Step 7: Commit API client**

Run:

```bash
git add Sources/ClashSpeedbarCore Tests/ClashSpeedbarCoreTests
git commit -m "feat: add clash api client"
```

## Task 4: Format Menu Bar Status

**Files:**
- Create: `Sources/ClashSpeedbarCore/StatusFormatter.swift`
- Create: `Tests/ClashSpeedbarCoreTests/StatusFormatterTests.swift`

- [ ] **Step 1: Write failing formatter tests**

Write `Tests/ClashSpeedbarCoreTests/StatusFormatterTests.swift`:

```swift
import XCTest
@testable import ClashSpeedbarCore

final class StatusFormatterTests: XCTestCase {
    func testExtractsRegionCodeFromNodeName() {
        let formatter = StatusFormatter()

        XCTAssertEqual(formatter.abbreviation(for: "🇯🇵 JP 01 Premium"), "JP")
        XCTAssertEqual(formatter.abbreviation(for: "Hong Kong HK 02"), "HK")
        XCTAssertEqual(formatter.abbreviation(for: "Singapore SG Relay"), "SG")
    }

    func testFallsBackToFirstSixCharacters() {
        let formatter = StatusFormatter()

        XCTAssertEqual(formatter.abbreviation(for: "自定义节点ABC"), "自定义节点A")
    }

    func testFormatsFastDelayAsGreenText() {
        let status = StatusFormatter().format(nodeName: "🇯🇵 JP 01", delay: .milliseconds(86))

        XCTAssertEqual(status, MenuStatus(title: "JP 86ms", color: .green))
    }

    func testFormatsMediumDelayAsOrangeText() {
        let status = StatusFormatter().format(nodeName: "JP 01", delay: .milliseconds(182))

        XCTAssertEqual(status, MenuStatus(title: "JP 182ms", color: .orange))
    }

    func testFormatsSlowDelayAsRedText() {
        let status = StatusFormatter().format(nodeName: "JP 01", delay: .milliseconds(420))

        XCTAssertEqual(status, MenuStatus(title: "JP 420ms", color: .red))
    }

    func testFormatsTimeoutAsRedText() {
        let status = StatusFormatter().format(nodeName: "JP 01", delay: .timeout)

        XCTAssertEqual(status, MenuStatus(title: "JP timeout", color: .red))
    }

    func testFormatsErrorMessageAsRedText() {
        let status = StatusFormatter().error("Clash off")

        XCTAssertEqual(status, MenuStatus(title: "Clash off", color: .red))
    }
}
```

- [ ] **Step 2: Run formatter tests and verify they fail for missing symbols**

Run:

```bash
swift test --filter StatusFormatterTests
```

Expected: FAIL because `StatusFormatter`, `DelayValue`, `MenuStatus`, and `MenuTextColor` are not defined.

- [ ] **Step 3: Implement formatter**

Write `Sources/ClashSpeedbarCore/StatusFormatter.swift`:

```swift
import Foundation

public enum MenuTextColor: Equatable {
    case green
    case orange
    case red
}

public enum DelayValue: Equatable {
    case milliseconds(Int)
    case timeout
}

public struct MenuStatus: Equatable {
    public let title: String
    public let color: MenuTextColor

    public init(title: String, color: MenuTextColor) {
        self.title = title
        self.color = color
    }
}

public struct StatusFormatter {
    private let regionCodes = ["HK", "JP", "US", "SG", "TW", "KR"]

    public init() {}

    public func abbreviation(for nodeName: String) -> String {
        let uppercased = nodeName.uppercased()

        for code in regionCodes {
            let pattern = "(^|[^A-Z])\(code)([^A-Z]|$)"
            if uppercased.range(of: pattern, options: .regularExpression) != nil {
                return code
            }
        }

        return String(nodeName.prefix(6))
    }

    public func format(nodeName: String, delay: DelayValue) -> MenuStatus {
        let abbreviation = abbreviation(for: nodeName)

        switch delay {
        case .milliseconds(let value):
            return MenuStatus(title: "\(abbreviation) \(value)ms", color: color(for: value))
        case .timeout:
            return MenuStatus(title: "\(abbreviation) timeout", color: .red)
        }
    }

    public func error(_ title: String) -> MenuStatus {
        MenuStatus(title: title, color: .red)
    }

    private func color(for delay: Int) -> MenuTextColor {
        if delay < 150 {
            return .green
        }

        if delay < 300 {
            return .orange
        }

        return .red
    }
}
```

- [ ] **Step 4: Run formatter tests**

Run:

```bash
swift test --filter StatusFormatterTests
```

Expected: PASS.

- [ ] **Step 5: Run all tests**

Run:

```bash
swift test
```

Expected: PASS.

- [ ] **Step 6: Commit formatter**

Run:

```bash
git add Sources/ClashSpeedbarCore Tests/ClashSpeedbarCoreTests
git commit -m "feat: format menu bar status"
```

## Task 5: Orchestrate One Refresh Pass

**Files:**
- Create: `Sources/ClashSpeedbarCore/AppConstants.swift`
- Create: `Sources/ClashSpeedbarCore/RefreshService.swift`
- Create: `Tests/ClashSpeedbarCoreTests/RefreshServiceTests.swift`

- [x] **Step 1: Write failing refresh service tests**

Write `Tests/ClashSpeedbarCoreTests/RefreshServiceTests.swift`:

```swift
import Foundation
import XCTest
@testable import ClashSpeedbarCore

final class RefreshServiceTests: XCTestCase {
    func testRefreshReturnsFormattedDelayForCurrentNode() async {
        let client = StubClashClient(node: "🇯🇵 JP 01", delay: 86)
        let service = RefreshService(
            configReader: StubConfigReader(result: .success(testConfig)),
            clientFactory: StubClientFactory(client: client),
            formatter: StatusFormatter(),
            groupName: "🚀 节点选择",
            timeoutMilliseconds: 5000,
            testURL: URL(string: "https://www.gstatic.com/generate_204")!
        )

        let status = await service.refresh()

        XCTAssertEqual(status, MenuStatus(title: "JP 86ms", color: .green))
        XCTAssertEqual(client.requestedGroupName, "🚀 节点选择")
        XCTAssertEqual(client.requestedProxyName, "🇯🇵 JP 01")
        XCTAssertEqual(client.requestedTimeout, 5000)
    }

    func testMissingConfigMapsToNoConfig() async {
        let service = RefreshService(
            configReader: StubConfigReader(result: .failure(ConfigError.missingConfigFile(URL(fileURLWithPath: "/missing")))),
            clientFactory: StubClientFactory(client: StubClashClient(node: "JP 01", delay: 86)),
            formatter: StatusFormatter()
        )

        let status = await service.refresh()

        XCTAssertEqual(status, MenuStatus(title: "No config", color: .red))
    }

    func testUnauthorizedMapsToAuthError() async {
        let client = StubClashClient(nodeError: ClashAPIError.unauthorized)
        let service = RefreshService(
            configReader: StubConfigReader(result: .success(testConfig)),
            clientFactory: StubClientFactory(client: client),
            formatter: StatusFormatter()
        )

        let status = await service.refresh()

        XCTAssertEqual(status, MenuStatus(title: "Auth error", color: .red))
    }

    func testDelayTimeoutKeepsNodeName() async {
        let client = StubClashClient(node: "JP 01", delayError: URLError(.timedOut))
        let service = RefreshService(
            configReader: StubConfigReader(result: .success(testConfig)),
            clientFactory: StubClientFactory(client: client),
            formatter: StatusFormatter()
        )

        let status = await service.refresh()

        XCTAssertEqual(status, MenuStatus(title: "JP timeout", color: .red))
    }

    func testConnectionFailureMapsToClashOff() async {
        let client = StubClashClient(nodeError: URLError(.cannotConnectToHost))
        let service = RefreshService(
            configReader: StubConfigReader(result: .success(testConfig)),
            clientFactory: StubClientFactory(client: client),
            formatter: StatusFormatter()
        )

        let status = await service.refresh()

        XCTAssertEqual(status, MenuStatus(title: "Clash off", color: .red))
    }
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
```

- [x] **Step 2: Run refresh tests and verify they fail for missing symbols**

Run:

```bash
swift test --filter RefreshServiceTests
```

Expected: FAIL because `AppConstants`, `RefreshService`, `ClashClientMaking`, and `DefaultClashClientFactory` are not defined.

- [x] **Step 3: Add app constants**

Write `Sources/ClashSpeedbarCore/AppConstants.swift`:

```swift
import Foundation

public enum AppConstants {
    public static let defaultGroupName = "🚀 节点选择"
    public static let refreshInterval: TimeInterval = 10
    public static let timeoutMilliseconds = 5000
    public static let testURL = URL(string: "https://www.gstatic.com/generate_204")!
}
```

- [x] **Step 4: Implement refresh service**

Write `Sources/ClashSpeedbarCore/RefreshService.swift`:

```swift
import Foundation

public protocol ClashClientMaking {
    func makeClient(config: ClashConfig) -> ClashClientProtocol
}

public struct DefaultClashClientFactory: ClashClientMaking {
    public init() {}

    public func makeClient(config: ClashConfig) -> ClashClientProtocol {
        ClashClient(config: config)
    }
}

public final class RefreshService {
    private let configReader: ClashConfigReading
    private let clientFactory: ClashClientMaking
    private let formatter: StatusFormatter
    private let groupName: String
    private let timeoutMilliseconds: Int
    private let testURL: URL

    public init(
        configReader: ClashConfigReading = ClashConfigReader(),
        clientFactory: ClashClientMaking = DefaultClashClientFactory(),
        formatter: StatusFormatter = StatusFormatter(),
        groupName: String = AppConstants.defaultGroupName,
        timeoutMilliseconds: Int = AppConstants.timeoutMilliseconds,
        testURL: URL = AppConstants.testURL
    ) {
        self.configReader = configReader
        self.clientFactory = clientFactory
        self.formatter = formatter
        self.groupName = groupName
        self.timeoutMilliseconds = timeoutMilliseconds
        self.testURL = testURL
    }

    public func refresh() async -> MenuStatus {
        do {
            let config = try configReader.readDefaultConfig()
            let client = clientFactory.makeClient(config: config)
            let node = try await client.currentNode(in: groupName)

            do {
                let delay = try await client.delay(
                    for: node,
                    timeout: timeoutMilliseconds,
                    testURL: testURL
                )

                return formatter.format(nodeName: node, delay: .milliseconds(delay))
            } catch let urlError as URLError where urlError.code == .timedOut {
                return formatter.format(nodeName: node, delay: .timeout)
            }
        } catch ConfigError.missingConfigFile(_) {
            return formatter.error("No config")
        } catch ConfigError.unreadableConfig(_) {
            return formatter.error("No config")
        } catch ConfigError.missingExternalController {
            return formatter.error("No API")
        } catch ConfigError.invalidExternalController(_) {
            return formatter.error("No API")
        } catch ClashAPIError.unauthorized {
            return formatter.error("Auth error")
        } catch ClashAPIError.notFound {
            return formatter.error("No group")
        } catch ClashAPIError.missingCurrentNode {
            return formatter.error("No group")
        } catch is URLError {
            return formatter.error("Clash off")
        } catch {
            return formatter.error("Clash off")
        }
    }
}
```

- [x] **Step 5: Run refresh tests**

Run:

```bash
swift test --filter RefreshServiceTests
```

Expected: PASS.

- [x] **Step 6: Run all tests**

Run:

```bash
swift test
```

Expected: PASS.

- [ ] **Step 7: Commit refresh service**

Run:

```bash
git add Sources/ClashSpeedbarCore Tests/ClashSpeedbarCoreTests
git commit -m "feat: orchestrate clash refresh"
```

## Task 6: Add Native AppKit Menu Bar App

**Files:**
- Replace: `Sources/ClashSpeedbar/main.swift`
- Create: `Sources/ClashSpeedbar/AppDelegate.swift`
- Create: `Sources/ClashSpeedbar/MenuBarController.swift`

- [x] **Step 1: Run all tests before UI integration**

Run:

```bash
swift test
```

Expected: PASS.

- [x] **Step 2: Replace executable entry point**

Write `Sources/ClashSpeedbar/main.swift`:

```swift
import AppKit

let app = NSApplication.shared
let delegate = AppDelegate()

app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
```

- [x] **Step 3: Add app delegate**

Write `Sources/ClashSpeedbar/AppDelegate.swift`:

```swift
import AppKit
import ClashSpeedbarCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = MenuBarController(refreshService: RefreshService())
        menuBarController = controller
        controller.start()
    }
}
```

- [x] **Step 4: Add menu bar controller**

Write `Sources/ClashSpeedbar/MenuBarController.swift`:

```swift
import AppKit
import ClashSpeedbarCore

final class MenuBarController: NSObject {
    private let refreshService: RefreshService
    private let statusItem: NSStatusItem
    private var timer: Timer?
    private var refreshTask: Task<Void, Never>?

    init(refreshService: RefreshService) {
        self.refreshService = refreshService
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configureMenu()
    }

    deinit {
        timer?.invalidate()
        refreshTask?.cancel()
    }

    func start() {
        apply(MenuStatus(title: "Loading", color: .orange))
        refreshNow()

        timer = Timer.scheduledTimer(
            withTimeInterval: AppConstants.refreshInterval,
            repeats: true
        ) { [weak self] _ in
            self?.refreshNow()
        }
    }

    private func configureMenu() {
        let menu = NSMenu()

        let refreshItem = NSMenuItem(
            title: "Refresh Now",
            action: #selector(refreshNowFromMenu),
            keyEquivalent: "r"
        )
        refreshItem.target = self
        menu.addItem(refreshItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func refreshNowFromMenu() {
        refreshNow()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func refreshNow() {
        refreshTask?.cancel()

        refreshTask = Task { [weak self] in
            guard let self else {
                return
            }

            let status = await refreshService.refresh()

            await MainActor.run {
                self.apply(status)
            }
        }
    }

    private func apply(_ status: MenuStatus) {
        let attributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: status.color.nsColor
        ]

        statusItem.button?.attributedTitle = NSAttributedString(
            string: status.title,
            attributes: attributes
        )
    }
}

private extension MenuTextColor {
    var nsColor: NSColor {
        switch self {
        case .green:
            return .systemGreen
        case .orange:
            return .systemOrange
        case .red:
            return .systemRed
        }
    }
}
```

- [x] **Step 5: Build the executable**

Run:

```bash
swift build
```

Expected: build succeeds and produces `.build/debug/ClashSpeedbar`.

- [x] **Step 6: Run all tests**

Run:

```bash
swift test
```

Expected: PASS.

- [x] **Step 7: Commit AppKit menu bar app**

Run:

```bash
git add Sources/ClashSpeedbar
git commit -m "feat: add native menu bar app"
```

## Task 7: Manual Verification Against Local Clash Verge Rev

**Files:**
- Modify: `docs/superpowers/plans/2026-06-22-clash-speedbar-implementation.md`

- [x] **Step 1: Run full automated verification**

Run:

```bash
swift test
swift build
```

Expected: both commands succeed on a healthy Command Line Tools install.

On this machine, plain `swift test`/`swift build` are replaced by the temporary `swift-test`/`swift-build` commands described in the Local toolchain note above. The recorded verification used that temporary SwiftPM path and passed.

- [x] **Step 2: Launch the app**

Run:

```bash
swift run ClashSpeedbar
```

Expected: command keeps running because the app is alive in the menu bar.

- [x] **Step 3: Verify Clash running state**

With Clash Verge Rev running, inspect the macOS menu bar.

Expected: menu bar shows compact colored text like:

```text
JP 86ms
```

The exact node prefix and delay can differ.

- [x] **Step 4: Verify menu actions**

Click the menu bar text.

Expected menu items:

```text
Refresh Now
Quit
```

Click `Refresh Now`.

Expected: text refreshes without app crash.

- [x] **Step 5: Verify quit action**

Click `Quit`.

Expected: app exits and `swift run ClashSpeedbar` returns to the shell.

- [ ] **Step 6: Verify Clash stopped state**

Not executed yet. Stopping Clash Verge Rev would disrupt the user's active proxy/network session, so this remains unchecked until the user explicitly wants that live interruption. The connection-failure behavior is covered by `connectionFailureMapsToClashOff`.

Stop Clash Verge Rev or stop its core process, then run:

```bash
swift run ClashSpeedbar
```

Expected: menu bar shows:

```text
Clash off
```

Click `Quit` after confirming the state.

- [ ] **Step 7: Mark this plan task complete**

After manual checks pass, update only this task's checkboxes in `docs/superpowers/plans/2026-06-22-clash-speedbar-implementation.md` from `- [ ]` to `- [x]`.

- [ ] **Step 8: Commit verification status**

Run:

```bash
git add docs/superpowers/plans/2026-06-22-clash-speedbar-implementation.md
git commit -m "docs: record clash speedbar verification"
```

## Final Validation

Run:

```bash
git status --short
swift test
swift build
```

Expected:

```text
git status --short
# no output

swift test
# all tests pass

swift build
# build succeeds
```

On this machine, use the temporary `swift-test`/`swift-build` commands from the Local toolchain note instead of plain `swift test`/`swift build`.

The `.superpowers/` directory may remain locally ignored by `.gitignore`; it must not appear in normal `git status --short` output.
