import AppKit
import ClashSpeedbarCore

final class MenuBarController: NSObject {
    private let refreshService: RefreshService
    private let statusItem: NSStatusItem
    private var timer: Timer?
    private var refreshTask: Task<Void, Never>?
    private var refreshGeneration = 0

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
        refreshGeneration += 1
        let currentGeneration = refreshGeneration

        refreshTask = Task { [weak self] in
            guard let self else {
                return
            }

            let status = await refreshService.refresh()

            await MainActor.run {
                guard currentGeneration == self.refreshGeneration, !Task.isCancelled else {
                    return
                }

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
