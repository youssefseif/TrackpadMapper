import AppKit
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var windowController: MainWindowController?
    private var statusItem: NSStatusItem?
    private var stateMenuItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        windowController = MainWindowController()
        windowController?.showWindow(nil)
        windowController?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        installStatusItem()
        // Accessibilità (inviare tasti/click) + Multitouch globale stile Glide
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.ensureAccessibility()
            if let store = self?.windowController?.store {
                MTGlobalRecognizer.shared.start(store: store)
            }
        }
    }

    /// Chiede il permesso di Accessibilità una volta (serve per scorciatoie e click).
    private func ensureAccessibility() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if AXIsProcessTrustedWithOptions(opts) {
            windowController?.store.note("Accessibilità: permessi OK ✅")
        } else {
            windowController?.store.note("Accessibilità: consenti in Impostazioni → Privacy, poi riavvia l'app.")
        }
    }

    // MARK: - L'app resta sempre accesa

    /// Chiudere la finestra non chiude l'app: i gesti continuano a funzionare.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    /// All'uscita vera (menu bar → Esci) ferma il riconoscitore globale.
    func applicationWillTerminate(_ notification: Notification) {
        MTGlobalRecognizer.shared.stop()
    }

    /// Click sull'icona nel Dock: riapre la finestra (anche se era nascosta).
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        windowController?.showMainWindow()
        return true
    }

    /// Icona nella barra dei menu: riapri la finestra o esci davvero.
    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let img = NSImage(systemSymbolName: "hand.draw", accessibilityDescription: "TrackpadMapper")
        img?.isTemplate = true
        item.button?.image = img
        item.button?.toolTip = "TrackpadMapper — sempre attiva"

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        let show = NSMenuItem(title: "Apri TrackpadMapper", action: #selector(showWindow), keyEquivalent: "")
        show.target = self
        menu.addItem(show)
        let state = NSMenuItem(title: "Stato: —", action: nil, keyEquivalent: "")
        state.isEnabled = false
        menu.addItem(state)
        stateMenuItem = state
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Esci da TrackpadMapper", action: #selector(quit), keyEquivalent: "q")
        quit.keyEquivalentModifierMask = .command
        quit.target = self
        menu.addItem(quit)
        item.menu = menu
        statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let on = windowController?.store.masterEnabled ?? false
        stateMenuItem?.title = on ? "Mappatura ATTIVA ✅ (resta accesa)" : "Mappatura FERMA ⛔ (resta accesa)"
    }

    @objc private func showWindow() {
        windowController?.showMainWindow()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

@main
struct Main {
    static func main() {
        let delegate = AppDelegate()
        let app = NSApplication.shared
        app.delegate = delegate
        // Niente icona nel Dock né in ⌘Tab: solo l'icona nella barra dei menu.
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
