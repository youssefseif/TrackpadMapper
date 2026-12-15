import AppKit

/// Esegue l'azione riprogrammata quando un gesto scatta.
enum ActionRunner {
    static func run(gestureId: String, action: GestureAction, store: GestureStore) {
        // Il routing (master switch + trigger attivi) avviene nel detector / nelle sessioni
        // continue: qui eseguiamo e basta. `name` preferisce il nome personalizzato del trigger
        // quando gestureId è in realtà un trigger id? No: gestureId resta l'id gesto.
        guard store.masterEnabled else { return }
        let name = TrackpadGesture.byId(gestureId)?.name ?? gestureId
        switch action.type {
        case .none:
            store.note("\(name): bloccato ⛔ (nessuna azione)")
        case .notification:
            notify(body: action.value.isEmpty ? name : action.value)
            store.note("\(name) → notifica")
        case .volumeFollow:
            store.note("\(name): «Volume segue movimento» funziona solo in Mentre si muove (gesti fluidi).")
        case .brightnessFollow:
            store.note("\(name): «Luminosità segue movimento» funziona solo in Mentre si muove (gesti fluidi).")
        case .shellValue:
            runShellWithValue(action.value, value: 100, delta: 0, store: store, name: name)
        case .openURL:
            openURLOrApp(action.value, store: store, name: name)
        case .openApp:
            openApp(action.value, store: store, name: name)
        case .openFile:
            openPath(action.value, store: store, name: name)
        case .shell:
            runShell(action.value, store: store, name: name)
        case .appleScript:
            runAppleScript(action.value, store: store, name: name)
        case .say:
            runShell("say \"\(action.value.replacingOccurrences(of: "\"", with: "'").prefix(300))\"", store: store, name: name)
        case .shortcut:
            runShortcut(action.value, store: store, name: name)
        case .typeText:
            typeText(action.value, store: store, name: name)

        // Preset senza parametri
        case .clickLeft: click(button: .left, count: 1, store: store, name: name)
        case .clickRight: click(button: .right, count: 1, store: store, name: name)
        case .middleClick: click(button: .center, count: 1, store: store, name: name)
        case .middleDown: mouseDown(button: .center, store: store, name: name, label: "Middle DOWN")
        case .middleUp: mouseUp(button: .center, store: store, name: name, label: "Middle UP")
        case .doubleClick: click(button: .left, count: 2, store: store, name: name)
        case .copy: sendKey(8, flags: .maskCommand, store: store, name: name, label: "Copia")
        case .paste: sendKey(9, flags: .maskCommand, store: store, name: name, label: "Incolla")
        case .cut: sendKey(7, flags: .maskCommand, store: store, name: name, label: "Taglia")
        case .undo: sendKey(6, flags: .maskCommand, store: store, name: name, label: "Annulla")
        case .redo: sendKey(6, flags: [.maskCommand, .maskShift], store: store, name: name, label: "Ripeti")
        case .save: sendKey(1, flags: .maskCommand, store: store, name: name, label: "Salva")
        case .selectAll: sendKey(0, flags: .maskCommand, store: store, name: name, label: "Seleziona tutto")
        case .find: sendKey(3, flags: .maskCommand, store: store, name: name, label: "Cerca")
        case .newTab: sendKey(17, flags: .maskCommand, store: store, name: name, label: "Nuova scheda")
        case .closeTab, .closeWindow: sendKey(13, flags: .maskCommand, store: store, name: name, label: "Chiudi")
        case .reopenTab: sendKey(17, flags: [.maskCommand, .maskShift], store: store, name: name, label: "Riapri scheda")
        case .browserBack: sendKey(33, flags: .maskCommand, store: store, name: name, label: "Indietro")
        case .browserForward: sendKey(30, flags: .maskCommand, store: store, name: name, label: "Avanti")
        case .mediaPlayPause: NXMediaKey.post(NXMediaKey.play, store: store, name: name, label: "Play/Pausa")
        case .mediaNext: NXMediaKey.post(NXMediaKey.next, store: store, name: name, label: "Brano successivo")
        case .mediaPrev: NXMediaKey.post(NXMediaKey.previous, store: store, name: name, label: "Brano precedente")
        case .volumeUp: NXMediaKey.post(NXMediaKey.soundUp, store: store, name: name, label: "Volume +")
        case .volumeDown: NXMediaKey.post(NXMediaKey.soundDown, store: store, name: name, label: "Volume −")
        case .mute: NXMediaKey.post(NXMediaKey.mute, store: store, name: name, label: "Muto")
        case .minimize: sendKey(46, flags: .maskCommand, store: store, name: name, label: "Minimizza")
        case .fullscreen: sendKey(3, flags: [.maskControl, .maskCommand], store: store, name: name, label: "Schermo intero")
        case .quitApp: sendKey(12, flags: .maskCommand, store: store, name: name, label: "Esci app")
        case .hideApp: sendKey(4, flags: .maskCommand, store: store, name: name, label: "Nascondi app")
        case .switchApp: sendKey(48, flags: .maskCommand, store: store, name: name, label: "Cambia app")
        case .missionControl: sendKey(126, flags: .maskControl, store: store, name: name, label: "Mission Control")
        case .appExpose: sendKey(125, flags: .maskControl, store: store, name: name, label: "App Exposé")
        case .showDesktop: sendKey(103, flags: [], store: store, name: name, label: "Mostra desktop")
        case .launchpad: sendKey(118, flags: [], store: store, name: name, label: "Launchpad")
        case .spotlight: sendKey(49, flags: .maskCommand, store: store, name: name, label: "Spotlight")
        case .lockScreen: sendKey(12, flags: [.maskControl, .maskCommand], store: store, name: name, label: "Blocca schermo")
        case .screensaver: runShell("open -a ScreenSaverEngine", store: store, name: name)
        case .sleep: runShell("pmset sleepnow", store: store, name: name)
        case .logout: runAppleScript("tell application \"System Events\" to log out", store: store, name: name)
        case .screenshot: runShell("screencapture -i ~/Desktop/TrackpadMapper-$(date +%Y%m%d-%H%M%S).png", store: store, name: name)
        case .emptyTrash: runAppleScript("tell application \"Finder\" to empty trash", store: store, name: name)
        case .doNotDisturb:
            runShell("defaults -currentHost write ~/Library/Preferences/ByHost/com.apple.notificationcenterui doNotDisturb -boolean true && killall NotificationCenter 2>/dev/null; defaults -currentHost write ~/Library/Preferences/ByHost/com.apple.notificationcenterui doNotDisturb -boolean false", store: store, name: name)
        }
    }

    /// Tasti multimediali veri (NX_KEYTYPE via eventi systemDefined): funzionano in
    /// qualsiasi app e non dipendono dalla modalità dei tasti funzione. Richiedono
    /// il permesso di Accessibilità come tutti gli eventi sintetici.
    enum NXMediaKey {
        static let soundUp = 0, soundDown = 1
        static let brightnessUp = 2, brightnessDown = 3
        static let mute = 7
        static let play = 16, next = 17, previous = 18

        static func post(_ key: Int, store: GestureStore, name: String, label: String) {
            for state in [0xA, 0xB] {  // NX_KEYDOWN / NX_KEYUP
                let ev = NSEvent.otherEvent(with: .systemDefined, location: .zero,
                    modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: 0, context: nil, subtype: 8,  // NX_SUBTYPE_AUX_CONTROL_BUTTONS
                    data1: (key << 16) | (state << 8), data2: -1)
                ev?.cgEvent?.post(tap: .cghidEventTap)
            }
            store.note("\(name) → \(label)")
        }
    }

    // MARK: - Primitive

    static func sendKey(_ keyCode: CGKeyCode, flags: CGEventFlags, store: GestureStore, name: String, label: String) {
        let src = CGEventSource(stateID: .hidSystemState)
        let down = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: true)
        let up = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: false)
        down?.flags = flags
        down?.post(tap: .cghidEventTap)
        up?.flags = flags
        up?.post(tap: .cghidEventTap)
        store.note("\(name) → \(label)")
    }

    static func runShortcut(_ spec: String, store: GestureStore, name: String) {
        let parsed = parseShortcut(spec)
        guard let keyCode = parsed.keyCode else {
            store.note("\(name): shortcut non valida '\(spec)'. Usa es. cmd+c, cmd+shift+t, alt+left")
            return
        }
        sendKey(keyCode, flags: parsed.flags, store: store, name: name, label: "⌨️ \(spec)")
    }

    struct ParsedShortcut { var keyCode: CGKeyCode?; var flags: CGEventFlags }

    static func parseShortcut(_ spec: String) -> ParsedShortcut {
        let parts = spec.lowercased().split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces) }
        var flags: CGEventFlags = []
        var keyPart: String? = nil
        for p in parts {
            switch p {
            case "cmd", "command", "⌘": flags.insert(.maskCommand)
            case "ctrl", "control", "⌃": flags.insert(.maskControl)
            case "alt", "option", "opt", "⌥": flags.insert(.maskAlternate)
            case "shift", "⇧": flags.insert(.maskShift)
            case "fn": flags.insert(.maskSecondaryFn)
            default: keyPart = String(p)
            }
        }
        guard let k = keyPart else { return .init(keyCode: nil, flags: flags) }
        if k.count == 1, let scalar = k.uppercased().unicodeScalars.first {
            let map: [UInt32: CGKeyCode] = [
                65: 0, 83: 1, 68: 2, 70: 3, 72: 4, 71: 5, 90: 6, 88: 7, 67: 8, 86: 9,
                66: 11, 81: 12, 87: 13, 69: 14, 82: 15, 89: 16, 84: 17, 73: 34, 79: 31,
                85: 32, 80: 35, 76: 37, 74: 38, 75: 40, 77: 46, 78: 45
            ]
            if let code = map[scalar.value] { return .init(keyCode: code, flags: flags) }
        }
        let specials: [String: CGKeyCode] = [
            "left": 123, "right": 124, "down": 125, "up": 126,
            "space": 49, "tab": 48, "return": 36, "enter": 36, "esc": 53, "escape": 53, "delete": 51,
            "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100,
            "f9": 101, "f10": 109, "f11": 103, "f12": 111,
            "-": 27, "=": 24, "+": 24, "[": 33, "]": 30, ";": 41, "'": 39, ",": 43, ".": 47, "/": 44
        ]
        if let n = Int(k), (0...9).contains(n) {
            let numMap = [29, 18, 19, 20, 21, 23, 22, 26, 28, 25]
            return .init(keyCode: CGKeyCode(numMap[n]), flags: flags)
        }
        return .init(keyCode: specials[k], flags: flags)
    }

    /// Digita testo ovunque: lo mette negli appunti e incolla con ⌘V (ripristino non distruttivo omesso per semplicità).
    static func typeText(_ text: String, store: GestureStore, name: String) {
        guard !text.isEmpty else { store.note("\(name): testo vuoto"); return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        // piccola pausa per far aggiornare gli appunti
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            sendKey(9, flags: .maskCommand, store: store, name: name, label: "✍️ digitato: \(text.prefix(60))")
        }
    }

    enum MouseButton { case left, right, center }

    /// DOWN senza UP: resta premuto finché l'azione UP corrispondente scatta (al rilascio dita).
    static func mouseDown(button: MouseButton, store: GestureStore, name: String, label: String) {
        let point = mousePoint()
        let cgBtn: CGMouseButton = button == .right ? .right : .center
        let type: CGEventType = button == .right ? .rightMouseDown : .otherMouseDown
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: cgBtn)?.post(tap: .cghidEventTap)
        store.note("\(name) → \(label) (premuto)")
    }

    static func mouseUp(button: MouseButton, store: GestureStore, name: String, label: String) {
        let point = mousePoint()
        let cgBtn: CGMouseButton = button == .right ? .right : .center
        let type: CGEventType = button == .right ? .rightMouseUp : .otherMouseUp
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: cgBtn)?.post(tap: .cghidEventTap)
        store.note("\(name) → \(label) (rilasciato)")
    }

    static func mousePoint() -> CGPoint {
        let loc = NSEvent.mouseLocation
        // Coordinate globali: origine in alto a sinistra dello schermo primario.
        let primaryH = NSScreen.screens.first?.frame.height ?? 900
        return CGPoint(x: loc.x, y: primaryH - loc.y)
    }

    static func click(button: MouseButton, count: Int, store: GestureStore, name: String) {
        let point = mousePoint()
        for _ in 0..<max(1, count) {
            let downType: CGEventType
            let upType: CGEventType
            let cgBtn: CGMouseButton
            switch button {
            case .left: downType = .leftMouseDown; upType = .leftMouseUp; cgBtn = .left
            case .right: downType = .rightMouseDown; upType = .rightMouseUp; cgBtn = .right
            case .center: downType = .otherMouseDown; upType = .otherMouseUp; cgBtn = .center
            }
            CGEvent(mouseEventSource: nil, mouseType: downType, mouseCursorPosition: point, mouseButton: cgBtn)?.post(tap: .cghidEventTap)
            CGEvent(mouseEventSource: nil, mouseType: upType, mouseCursorPosition: point, mouseButton: cgBtn)?.post(tap: .cghidEventTap)
        }
        let label: String
        switch button {
        case .left: label = count > 1 ? "Doppio click" : "Click sinistro"
        case .right: label = "Click destro"
        case .center: label = "Middle-click"
        }
        store.note("\(name) → \(label)")
    }

    // MARK: - URL / App / File

    static func openApp(_ value: String, store: GestureStore, name: String) {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !v.isEmpty else { store.note("\(name): nome app vuoto (es. Notes, Safari, Spotify)"); return }
        runShell("open -a \"\(v.replacingOccurrences(of: "\"", with: ""))\"", store: store, name: name)
    }

    static func openPath(_ value: String, store: GestureStore, name: String) {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !v.isEmpty else { store.note("\(name): percorso vuoto (es. ~/Desktop)"); return }
        let expanded = (v as NSString).expandingTildeInPath
        NSWorkspace.shared.open(URL(fileURLWithPath: expanded))
        store.note("\(name) → 📁 \(v)")
    }

    static func openURLOrApp(_ value: String, store: GestureStore, name: String) {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !v.isEmpty else { store.note("\(name): URL vuoto"); return }
        if v.hasPrefix("open ") || v.hasPrefix("/") || v.hasSuffix(".app") {
            runShell(v, store: store, name: name); return
        }
        let urlStr = (v.contains("://") || v.hasPrefix("mailto:")) ? v : "https://\(v)"
        if let url = URL(string: urlStr) {
            NSWorkspace.shared.open(url)
            store.note("\(name) → 🔗 \(urlStr)")
        } else {
            store.note("\(name): URL non valido '\(v)'")
        }
    }

    // MARK: - Shell / AppleScript

    static func runShell(_ cmd: String, store: GestureStore, name: String) {
        let c = cmd.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !c.isEmpty else { store.note("\(name): comando vuoto"); return }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/zsh")
        proc.arguments = ["-lc", c]
        proc.terminationHandler = { p in
            DispatchQueue.main.async {
                store.note("\(name) → 💻 exit \(p.terminationStatus): \(c.prefix(80))")
            }
        }
        do { try proc.run() } catch {
            store.note("\(name): errore shell: \(error.localizedDescription)")
        }
    }

    static func runAppleScript(_ script: String, store: GestureStore, name: String) {
        let s = script.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { store.note("\(name): AppleScript vuoto"); return }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        proc.arguments = ["-e", s]
        proc.terminationHandler = { p in
            DispatchQueue.main.async {
                store.note("\(name) → 🍎 exit \(p.terminationStatus)")
            }
        }
        do { try proc.run() } catch {
            store.note("\(name): errore AppleScript: \(error.localizedDescription)")
        }
    }

    // MARK: - Motore continuo (gesti fluidi stile BTT)

    /// Esegue uno script con $TRIGGER_VALUE (0…100) e $TRIGGER_DELTA nell'ambiente.
    static func runShellWithValue(_ cmd: String, value: Double, delta: Double, store: GestureStore, name: String) {
        let c = cmd.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !c.isEmpty else { store.note("\(name): comando vuoto"); return }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/zsh")
        proc.arguments = ["-lc", c]
        var env = ProcessInfo.processInfo.environment
        env["TRIGGER_VALUE"] = String(format: "%.2f", value)
        env["TRIGGER_DELTA"] = String(format: "%.2f", delta)
        proc.environment = env
        proc.terminationHandler = { p in
            DispatchQueue.main.async {
                store.note("\(name) → 💻 exit \(p.terminationStatus) (val \(String(format: "%.0f", value)))")
            }
        }
        do { try proc.run() } catch {
            store.note("\(name): errore shell: \(error.localizedDescription)")
        }
    }

    static func notify(body: String) {
        let safe = body.replacingOccurrences(of: "\"", with: "'").prefix(200)
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        proc.arguments = ["-e", "display notification \"\(safe)\" with title \"TrackpadMapper\""]
        try? proc.run()
    }
}
