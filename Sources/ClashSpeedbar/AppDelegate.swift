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
