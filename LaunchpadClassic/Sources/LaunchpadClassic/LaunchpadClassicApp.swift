import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var overlay: LauncherOverlay?

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        overlay = LauncherOverlay()
        overlay?.show()
    }

    /// Click sull'icona nel Dock -> riapri l'overlay (come il vecchio Launchpad).
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        overlay?.show()
        return true
    }

    private func buildMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu(title: "LaunchpadClassic")
        appItem.submenu = appMenu
        let show = NSMenuItem(title: "Mostra Launchpad", action: #selector(showOverlay), keyEquivalent: "")
        show.target = self
        appMenu.addItem(show)
        appMenu.addItem(.separator())
        let quit = NSMenuItem(title: "Esci da LaunchpadClassic", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenu.addItem(quit)
        NSApp.mainMenu = main
    }

    @objc func showOverlay() {
        overlay?.show()
    }
}

@main
struct Main {
    static func main() {
        let delegate = AppDelegate()
        let app = NSApplication.shared
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }
}
