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
    private let regionRules = [
        RegionRule(code: "HK", aliases: ["HK", "HKG", "HONG KONG", "HONGKONG", "香港"]),
        RegionRule(code: "JP", aliases: ["JP", "JPN", "JAPAN", "TOKYO", "OSAKA", "日本", "东京", "東京", "大阪"]),
        RegionRule(code: "US", aliases: [
            "US", "USA", "UNITED STATES", "UNITED STATES OF AMERICA", "AMERICA",
            "LOS ANGELES", "SAN JOSE", "SEATTLE", "NEW YORK", "DALLAS", "CHICAGO",
            "美国", "美國", "洛杉矶", "洛杉磯", "圣何塞", "聖荷西", "西雅图", "西雅圖",
            "纽约", "紐約", "达拉斯", "達拉斯", "芝加哥"
        ]),
        RegionRule(code: "TW", aliases: ["TW", "TWN", "TAIWAN", "TAIPEI", "台湾", "台灣", "台北", "新北", "高雄"]),
        RegionRule(code: "SG", aliases: ["SG", "SGP", "SINGAPORE", "新加坡", "狮城", "獅城"]),
        RegionRule(code: "KR", aliases: ["KR", "KOR", "KOREA", "SOUTH KOREA", "SEOUL", "韩国", "韓國", "首尔", "首爾"]),
        RegionRule(code: "UK", aliases: ["UK", "GB", "GBR", "UNITED KINGDOM", "BRITAIN", "ENGLAND", "LONDON", "英国", "英國", "伦敦", "倫敦"]),
        RegionRule(code: "DE", aliases: ["DE", "DEU", "GERMANY", "FRANKFURT", "德国", "德國", "法兰克福", "法蘭克福"]),
        RegionRule(code: "FR", aliases: ["FR", "FRA", "FRANCE", "PARIS", "法国", "法國", "巴黎"]),
        RegionRule(code: "NL", aliases: ["NL", "NLD", "NETHERLANDS", "AMSTERDAM", "荷兰", "荷蘭", "阿姆斯特丹"]),
        RegionRule(code: "CA", aliases: ["CA", "CAN", "CANADA", "TORONTO", "VANCOUVER", "MONTREAL", "加拿大", "多伦多", "多倫多", "温哥华", "溫哥華", "蒙特利尔", "蒙特利爾"]),
        RegionRule(code: "AU", aliases: ["AU", "AUS", "AUSTRALIA", "SYDNEY", "MELBOURNE", "澳大利亚", "澳大利亞", "澳洲", "悉尼", "墨尔本", "墨爾本"]),
        RegionRule(code: "IN", aliases: ["IN", "IND", "INDIA", "MUMBAI", "DELHI", "印度", "孟买", "孟買", "德里"]),
        RegionRule(code: "TH", aliases: ["TH", "THA", "THAILAND", "BANGKOK", "泰国", "泰國", "曼谷"]),
        RegionRule(code: "VN", aliases: ["VN", "VNM", "VIETNAM", "越南"]),
        RegionRule(code: "PH", aliases: ["PH", "PHL", "PHILIPPINES", "MANILA", "菲律宾", "菲律賓", "马尼拉", "馬尼拉"]),
        RegionRule(code: "MY", aliases: ["MY", "MYS", "MALAYSIA", "KUALA LUMPUR", "马来西亚", "馬來西亞", "吉隆坡"]),
        RegionRule(code: "ID", aliases: ["ID", "IDN", "INDONESIA", "JAKARTA", "印度尼西亚", "印度尼西亞", "印尼", "雅加达", "雅加達"]),
        RegionRule(code: "RU", aliases: ["RU", "RUS", "RUSSIA", "MOSCOW", "俄罗斯", "俄羅斯", "莫斯科"]),
        RegionRule(code: "TR", aliases: ["TR", "TUR", "TURKEY", "ISTANBUL", "土耳其", "伊斯坦布尔", "伊斯坦堡"]),
        RegionRule(code: "BR", aliases: ["BR", "BRA", "BRAZIL", "SAO PAULO", "巴西", "圣保罗", "聖保羅"]),
        RegionRule(code: "AE", aliases: ["AE", "UAE", "UNITED ARAB EMIRATES", "DUBAI", "阿联酋", "阿聯酋", "迪拜"]),
        RegionRule(code: "IT", aliases: ["IT", "ITA", "ITALY", "MILAN", "ROME", "意大利", "米兰", "米蘭", "罗马", "羅馬"]),
        RegionRule(code: "ES", aliases: ["ES", "ESP", "SPAIN", "MADRID", "西班牙", "马德里", "馬德里"]),
        RegionRule(code: "CH", aliases: ["CH", "CHE", "SWITZERLAND", "ZURICH", "瑞士", "苏黎世", "蘇黎世"]),
        RegionRule(code: "SE", aliases: ["SE", "SWE", "SWEDEN", "STOCKHOLM", "瑞典", "斯德哥尔摩", "斯德哥爾摩"]),
        RegionRule(code: "CN", aliases: ["CN", "CHN", "CHINA", "MAINLAND", "中国", "中國", "大陆", "大陸", "内地", "內地"]),
        RegionRule(code: "MO", aliases: ["MO", "MACAU", "MACAO", "澳门", "澳門"])
    ]

    public init() {}

    public func abbreviation(for nodeName: String) -> String {
        let uppercasedName = nodeName.uppercased()

        for rule in regionRules {
            for alias in rule.aliases where contains(alias, in: nodeName, uppercasedName: uppercasedName) {
                return rule.code
            }
        }

        return nodeName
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

    private func contains(_ alias: String, in nodeName: String, uppercasedName: String) -> Bool {
        let uppercasedAlias = alias.uppercased()

        guard uppercasedAlias.containsASCIILetter else {
            return nodeName.contains(alias)
        }

        let pattern = "(^|[^A-Z])\(NSRegularExpression.escapedPattern(for: uppercasedAlias))([^A-Z]|$)"
        let range = NSRange(uppercasedName.startIndex..<uppercasedName.endIndex, in: uppercasedName)

        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return false
        }

        return regex.firstMatch(in: uppercasedName, range: range) != nil
    }
}

private struct RegionRule {
    let code: String
    let aliases: [String]
}

private extension String {
    var containsASCIILetter: Bool {
        unicodeScalars.contains { scalar in
            scalar.value >= 65 && scalar.value <= 90
        }
    }
}
