import Foundation

/// Rileva e risolve i conflitti coi gesti riservati di macOS, come fa Glide
/// (SystemGestureManager): lettura/scrittura dei defaults trackpad + Dock con
/// snapshot per il ripristino esatto. Senza questo, macOS consuma i gesti
/// prima dell'app e i trigger sembrano "non funzionare".
enum NativeGestureConflicts {
    private static let trackpadDomains = [
        "com.apple.AppleMultitouchTrackpad",
        "com.apple.driver.AppleBluetoothMultitouch.trackpad",
    ]
    private static let dockDomain = "com.apple.dock"
    private static let nativeOnValue = 2  // macOS salva "attivo" come conte dita, non bool

    struct NativeGesture {
        let key: String
        let title: String
        let defaultEnabled: Bool
        let dockKeys: [String]
    }

    static let threeFingerHoriz = NativeGesture(
        key: "TrackpadThreeFingerHorizSwipeGesture",
        title: "Swipe 3 dita ←/→ di sistema (cambia pagina/app)",
        defaultEnabled: true, dockKeys: [])
    static let threeFingerVert = NativeGesture(
        key: "TrackpadThreeFingerVertSwipeGesture",
        title: "Swipe 3 dita ↑/↓ di sistema (Mission Control / Exposé)",
        defaultEnabled: true,
        dockKeys: ["showMissionControlGestureEnabled", "showAppExposeGestureEnabled"])
    static let fourFingerHoriz = NativeGesture(
        key: "TrackpadFourFingerHorizSwipeGesture",
        title: "Swipe 4 dita ←/→ di sistema",
        defaultEnabled: false, dockKeys: [])
    static let fourFingerVert = NativeGesture(
        key: "TrackpadFourFingerVertSwipeGesture",
        title: "Swipe 4 dita ↑/↓ di sistema (Mission Control / Exposé)",
        defaultEnabled: false,
        dockKeys: ["showMissionControlGestureEnabled", "showAppExposeGestureEnabled"])
    static let threeFingerTap = NativeGesture(
        key: "TrackpadThreeFingerTapGesture",
        title: "Tocco 3 dita di sistema (Cerca/Lookup)",
        defaultEnabled: false, dockKeys: [])

    static let all = [threeFingerHoriz, threeFingerVert, fourFingerHoriz, fourFingerVert, threeFingerTap]

    struct Conflict {
        let native: NativeGesture
        let triggers: [String]  // nomi dei trigger utente in collisione
    }

    // MARK: - Rilevamento

    static func isNativeEnabled(_ g: NativeGesture) -> Bool {
        var sawValue = false
        for domain in trackpadDomains {
            if let v = UserDefaults(suiteName: domain)?.object(forKey: g.key) as? Int {
                if v != 0 { return true }
                sawValue = true
            }
        }
        return sawValue ? false : g.defaultEnabled
    }

    /// Conflitti tra i trigger dell'utente e i gesti nativi ancora attivi.
    static func currentConflicts(triggers: [GestureTrigger]) -> [Conflict] {
        var map: [String: [String]] = [:]
        func add(_ n: NativeGesture, _ label: String) { map[n.key, default: []].append(label) }
        for t in triggers where t.enabled {
            let label = t.displayName()
            switch t.gestureId {
            case "swipe_left_3f", "swipe_right_3f", "swipe_cont_3f": add(threeFingerHoriz, label)
            case "swipe_up_3f", "swipe_down_3f": add(threeFingerVert, label)
            case "swipe_left_4f", "swipe_right_4f", "swipe_cont_4f": add(fourFingerHoriz, label)
            case "swipe_up_4f", "swipe_down_4f": add(fourFingerVert, label)
            case "tap_3f", "click_3f", "tiptap_3f": add(threeFingerTap, label)
            default: break
            }
        }
        return all.compactMap { n in
            guard let labels = map[n.key], isNativeEnabled(n) else { return nil }
            return Conflict(native: n, triggers: labels)
        }
    }

    static func disabledByUs() -> [NativeGesture] {
        all.filter { backups()[$0.key] != nil }
    }

    // MARK: - Disattiva / ripristina (con snapshot)

    static func disable(_ gestures: [NativeGesture], store: GestureStore) {
        let todo = gestures.filter(isNativeEnabled)
        guard !todo.isEmpty else { store.note("Nessun gesto di sistema da disattivare."); return }
        DispatchQueue.global(qos: .utility).async {
            var bak = backups()
            for g in todo {
                if bak[g.key] == nil { bak[g.key] = snapshot(g) }
                for d in trackpadDomains { write(domain: d, key: g.key, int: 0) }
                for dk in g.dockKeys { write(domain: dockDomain, key: dk, bool: false) }
            }
            saveBackups(bak)
            runProcess("/usr/bin/killall", ["Dock"])
            DispatchQueue.main.async {
                store.note("Gesti di sistema disattivati (\(todo.count)). Il Dock è stato riavviato.")
            }
        }
    }

    static func restore(_ gestures: [NativeGesture], store: GestureStore) {
        guard !gestures.isEmpty else { return }
        DispatchQueue.global(qos: .utility).async {
            var bak = backups()
            for g in gestures {
                let saved = bak[g.key]
                for d in trackpadDomains {
                    write(domain: d, key: g.key, int: saved?[d + "/" + g.key] ?? nativeOnValue)
                }
                for dk in g.dockKeys {
                    write(domain: dockDomain, key: dk, bool: ((saved?[dockDomain + "/" + dk]) ?? 1) != 0)
                }
                bak[g.key] = nil
            }
            saveBackups(bak)
            runProcess("/usr/bin/killall", ["Dock"])
            DispatchQueue.main.async {
                store.note("Gesti di sistema ripristinati. Il Dock è stato riavviato.")
            }
        }
    }

    // MARK: - Backup

    private static let backupsKey = "trackpadmapper.nativeBackups.v1"

    private static func backups() -> [String: [String: Int]] {
        (UserDefaults.standard.dictionary(forKey: backupsKey) as? [String: [String: Int]]) ?? [:]
    }

    private static func saveBackups(_ b: [String: [String: Int]]) {
        if b.isEmpty { UserDefaults.standard.removeObject(forKey: backupsKey) }
        else { UserDefaults.standard.set(b, forKey: backupsKey) }
    }

    private static func snapshot(_ g: NativeGesture) -> [String: Int] {
        var s: [String: Int] = [:]
        for d in trackpadDomains {
            if let v = UserDefaults(suiteName: d)?.object(forKey: g.key) as? Int {
                s[d + "/" + g.key] = v
            }
        }
        for dk in g.dockKeys {
            if let v = UserDefaults(suiteName: dockDomain)?.object(forKey: dk) as? Int {
                s[dockDomain + "/" + dk] = v
            }
        }
        return s
    }

    private static func write(domain: String, key: String, int v: Int) {
        runProcess("/usr/bin/defaults", ["write", domain, key, "-int", String(v)])
    }

    private static func write(domain: String, key: String, bool v: Bool) {
        runProcess("/usr/bin/defaults", ["write", domain, key, "-bool", v ? "true" : "false"])
    }

    private static func runProcess(_ path: String, _ args: [String]) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
        p.waitUntilExit()
    }
}
