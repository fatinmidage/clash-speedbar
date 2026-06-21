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
            if rawLine.first == " " || rawLine.first == "\t" {
                continue
            }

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
