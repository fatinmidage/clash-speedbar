import Foundation

protocol ClashClientMaking {
    func makeClient(config: ClashConfig) -> ClashClientProtocol
}

struct DefaultClashClientFactory: ClashClientMaking {
    func makeClient(config: ClashConfig) -> ClashClientProtocol {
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

    public convenience init() {
        self.init(
            configReader: ClashConfigReader(),
            clientFactory: DefaultClashClientFactory(),
            formatter: StatusFormatter(),
            groupName: AppConstants.defaultGroupName,
            timeoutMilliseconds: AppConstants.timeoutMilliseconds,
            testURL: AppConstants.testURL
        )
    }

    init(
        configReader: ClashConfigReading,
        clientFactory: ClashClientMaking,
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
        } catch ConfigError.missingConfigFile {
            return formatter.error("No config")
        } catch ConfigError.unreadableConfig {
            return formatter.error("No config")
        } catch ConfigError.missingExternalController {
            return formatter.error("No API")
        } catch ConfigError.invalidExternalController {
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
