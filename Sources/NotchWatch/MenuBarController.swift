import AppKit
import ServiceManagement

/// A lightweight menu bar item that gives the otherwise-invisible app the two
/// controls users expect: a "Open at Login" toggle and a way to quit.
/// On the very first launch it registers itself as a login item; after that the
/// user is in charge via the menu (or System Settings → Login Items).
@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let loginItem = SMAppService.mainApp
    private let firstLaunchKey = "didRegisterLoginItem"

    override init() {
        super.init()

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "bell.badge", accessibilityDescription: "NotchWatch")
            button.image?.isTemplate = true
        }

        registerLoginItemOnFirstLaunch()

        let menu = NSMenu()
        menu.delegate = self          // refresh the login checkmark each time it opens
        statusItem.menu = menu
        rebuild(menu)
    }

    /// Register as a login item once, ever. We don't re-register on later launches
    /// so that a user who turns it off (here or in System Settings) stays off.
    private func registerLoginItemOnFirstLaunch() {
        guard !UserDefaults.standard.bool(forKey: firstLaunchKey) else { return }
        try? loginItem.register()
        UserDefaults.standard.set(true, forKey: firstLaunchKey)
    }

    private func rebuild(_ menu: NSMenu) {
        menu.removeAllItems()

        let header = NSMenuItem(title: "NotchWatch", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        let login = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = (loginItem.status == .enabled) ? .on : .off
        menu.addItem(login)

        let github = NSMenuItem(title: "NotchWatch on GitHub…", action: #selector(openGitHub), keyEquivalent: "")
        github.target = self
        menu.addItem(github)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit NotchWatch", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
    }

    // Keep the checkmark in sync if login state changed elsewhere.
    func menuNeedsUpdate(_ menu: NSMenu) { rebuild(menu) }

    @objc private func toggleLogin() {
        do {
            if loginItem.status == .enabled {
                try loginItem.unregister()
            } else {
                try loginItem.register()
            }
        } catch {
            NSLog("NotchWatch: failed to toggle login item: \(error.localizedDescription)")
        }
    }

    @objc private func openGitHub() {
        if let url = URL(string: "https://github.com/SamBenson/NotchWatch") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
