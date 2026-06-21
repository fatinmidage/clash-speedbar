import Foundation
import Testing
@testable import ClashSpeedbarCore

@Test func parsesExternalControllerAndSecret() throws {
    let yaml = """
    mixed-port: 7897
    external-controller: 127.0.0.1:9097
    secret: test-token
    """

    let config = try ClashConfigReader().parse(yaml)

    #expect(config.controllerURL.absoluteString == "http://127.0.0.1:9097")
    #expect(config.secret == "test-token")
}

@Test func parsesControllerWithoutSecret() throws {
    let yaml = """
    mixed-port: 7897
    external-controller: http://127.0.0.1:9097
    secret:
    """

    let config = try ClashConfigReader().parse(yaml)

    #expect(config.controllerURL.absoluteString == "http://127.0.0.1:9097")
    #expect(config.secret == nil)
}

@Test func supportsControllerWrittenAsPortOnly() throws {
    let yaml = """
    external-controller: :9097
    """

    let config = try ClashConfigReader().parse(yaml)

    #expect(config.controllerURL.absoluteString == "http://127.0.0.1:9097")
}

@Test func ignoresIndentedNestedKeys() throws {
    let yaml = """
    nested:
      external-controller: 10.0.0.1:9999
      secret: nested-secret
    external-controller: 127.0.0.1:9097
    secret: top-secret
    """

    let config = try ClashConfigReader().parse(yaml)

    #expect(config.controllerURL.absoluteString == "http://127.0.0.1:9097")
    #expect(config.secret == "top-secret")
}

@Test func throwsWhenExternalControllerIsMissing() {
    let yaml = """
    mixed-port: 7897
    secret: test-token
    """

    do {
        _ = try ClashConfigReader().parse(yaml)
        Issue.record("Expected missingExternalController")
    } catch let error as ConfigError {
        #expect(error == .missingExternalController)
    } catch {
        Issue.record("Unexpected error: \(error)")
    }
}
