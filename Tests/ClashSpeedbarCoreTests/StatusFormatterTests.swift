import Testing
@testable import ClashSpeedbarCore

@Test func abbreviatesKnownRegionCodesFromNodeNames() {
    let formatter = StatusFormatter()

    #expect(formatter.abbreviation(for: "🇯🇵 JP 01 Premium") == "JP")
    #expect(formatter.abbreviation(for: "Hong Kong HK 02") == "HK")
    #expect(formatter.abbreviation(for: "Singapore SG Relay") == "SG")
}

@Test func abbreviatesCommonRegionNamesFromNodeNames() {
    let formatter = StatusFormatter()

    #expect(formatter.abbreviation(for: "日本 东京 01 Premium") == "JP")
    #expect(formatter.abbreviation(for: "Hong Kong 02 Premium") == "HK")
    #expect(formatter.abbreviation(for: "美国 Los Angeles Premium") == "US")
    #expect(formatter.abbreviation(for: "台灣 Taipei 01") == "TW")
    #expect(formatter.abbreviation(for: "Germany Frankfurt 01") == "DE")
}

@Test func keepsUnknownRegionNodeName() {
    let formatter = StatusFormatter()

    #expect(formatter.abbreviation(for: "自定义节点ABC") == "自定义节点ABC")
}

@Test func formatsFastDelayAsGreenStatus() {
    let formatter = StatusFormatter()

    let status = formatter.format(nodeName: "🇯🇵 JP 01 Premium", delay: .milliseconds(86))

    #expect(status == MenuStatus(title: "JP 86ms", color: .green))
}

@Test func formatsMediumDelayAsOrangeStatus() {
    let formatter = StatusFormatter()

    let status = formatter.format(nodeName: "🇯🇵 JP 01 Premium", delay: .milliseconds(182))

    #expect(status == MenuStatus(title: "JP 182ms", color: .orange))
}

@Test func formatsSlowDelayAsRedStatus() {
    let formatter = StatusFormatter()

    let status = formatter.format(nodeName: "🇯🇵 JP 01 Premium", delay: .milliseconds(420))

    #expect(status == MenuStatus(title: "JP 420ms", color: .red))
}

@Test func formatsTimeoutAsRedStatus() {
    let formatter = StatusFormatter()

    let status = formatter.format(nodeName: "🇯🇵 JP 01 Premium", delay: .timeout)

    #expect(status == MenuStatus(title: "JP timeout", color: .red))
}

@Test func formatsErrorAsRedStatus() {
    let formatter = StatusFormatter()

    let status = formatter.error("Clash off")

    #expect(status == MenuStatus(title: "Clash off", color: .red))
}
