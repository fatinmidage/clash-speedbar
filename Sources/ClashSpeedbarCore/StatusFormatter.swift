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
        let uppercasedName = nodeName.uppercased()
        let fullRange = NSRange(uppercasedName.startIndex..<uppercasedName.endIndex, in: uppercasedName)

        for code in regionCodes {
            let pattern = "(^|[^A-Z])\(code)([^A-Z]|$)"
            guard let regex = try? NSRegularExpression(pattern: pattern) else {
                continue
            }

            if regex.firstMatch(in: uppercasedName, range: fullRange) != nil {
                return code
            }
        }

        return String(nodeName.prefix(6))
    }

    public func format(nodeName: String, delay: DelayValue) -> MenuStatus {
        let abbreviation = abbreviation(for: nodeName)

        switch delay {
        case .milliseconds(let milliseconds):
            return MenuStatus(
                title: "\(abbreviation) \(milliseconds)ms",
                color: color(for: milliseconds)
            )
        case .timeout:
            return MenuStatus(title: "\(abbreviation) timeout", color: .red)
        }
    }

    public func error(_ message: String) -> MenuStatus {
        MenuStatus(title: message, color: .red)
    }

    private func color(for milliseconds: Int) -> MenuTextColor {
        if milliseconds < 150 {
            return .green
        }

        if milliseconds < 300 {
            return .orange
        }

        return .red
    }
}
