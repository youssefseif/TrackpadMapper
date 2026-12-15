import AppKit

/// Motore dei gesti fluidi stile BTT: soglia di inizio, valore 0…100 che segue il
/// movimento, binding di aumento/diminuzione, azioni di begin/end.
///
/// Il detector chiama `update(trigger:delta:store:)` con il movimento incrementale
/// in unità raw (px per swipe/edge, magnificazione per pinch, gradi per rotazione)
/// e `finishAll(store:)` quando l'ultimo dito si alza.
enum ContinuousEngine {
    struct Session {
        var trigger: GestureTrigger
        var total: Double = 0        // movimento accumulato (unità raw, con segno)
        var lastTotal: Double = 0
        var begun: Bool = false
        var value: Double = 50       // valore 0…100 che segue il movimento
        var appliedVolume: Int? = nil
        var appliedBrightness: Int? = nil
        var volumeBase: Int? = nil
        var brightnessBase: Int? = nil
        var baseRequested: Bool = false
        var lastFire: Date = .distantPast
        var repeatAccum: Double = 0  // per azioni discrete ripetute in base alla distanza
    }

    private static var sessions: [String: Session] = [:]

    // MARK: - Ciclo di vita

    /// Movimento incrementale per un trigger. Ritorna true se il gesto è "begun".
    @discardableResult
    static func update(trigger: GestureTrigger, delta: Double, store: GestureStore) -> Bool {
        var s = sessions[trigger.id] ?? Session(trigger: trigger)
        s.trigger = trigger
        var d = delta
        if trigger.invertDirection { d = -d }
        s.total += d
        let name = trigger.displayName()
        if !s.begun {
            if abs(s.total) >= max(trigger.beginAmount, 0.0001) {
                s.begun = true
                sessions[trigger.id] = s
                store.note("\(name) → inizio movimento")
                if let b = trigger.beginAction, b.type != .none {
                    ActionRunner.run(gestureId: trigger.gestureId, action: b, store: store)
                }
                requestBase(trigger: trigger, store: store)
            } else {
                sessions[trigger.id] = s
                return false
            }
        }
        sessions[trigger.id] = s
        apply(trigger: trigger, delta: d, store: store, name: name)
        return true
    }

    /// Chiamato quando l'ultimo dito si alza: esegue le endAction e pulisce.
    /// Non esegue le azioni di fine se il gesto è stato interrotto prima del begin.
    static func finishAll(store: GestureStore) {
        for (id, s) in sessions {
            if s.begun, let e = s.trigger.endAction, e.type != .none {
                store.note("\(s.trigger.displayName()) → fine movimento")
                ActionRunner.run(gestureId: s.trigger.gestureId, action: e, store: store)
            }
            sessions.removeValue(forKey: id)
        }
    }

    static func reset(triggerId: String) {
        sessions.removeValue(forKey: triggerId)
    }

    // MARK: - Applicazione del valore

    private static func apply(trigger: GestureTrigger, delta: Double, store: GestureStore, name: String) {
        guard let cont = trigger.continuousAction, cont.type != .none else { return }
        var s = sessions[trigger.id] ?? Session(trigger: trigger)
        let percent = delta / max(trigger.fullRange, 0.0001) * 100.0
        let minInterval = 1.0 / max(trigger.maxRate, 1)
        let now = Date()

        switch cont.type {
        case .volumeFollow:
            s.value = clamp(s.value + percent, 0, 100)
            sessions[trigger.id] = s
            guard now.timeIntervalSince(s.lastFire) >= max(minInterval, 0.08) else { return }
            s.lastFire = now
            sessions[trigger.id] = s
            let base = s.volumeBase ?? 50
            setVolume(clampInt(base + Int(s.value - 50), 0, 100), store: store, name: name, sessionId: trigger.id)

        case .brightnessFollow:
            s.value = clamp(s.value + percent, 0, 100)
            sessions[trigger.id] = s
            guard now.timeIntervalSince(s.lastFire) >= max(minInterval, 0.12) else { return }
            s.lastFire = now
            sessions[trigger.id] = s
            let base = s.brightnessBase ?? 8
            nudgeBrightness(to: clampInt(base + Int((s.value - 50) / 100 * 16), 0, 16),
                            store: store, name: name, sessionId: trigger.id)

        case .shellValue:
            s.value += percent
            sessions[trigger.id] = s
            guard now.timeIntervalSince(s.lastFire) >= minInterval else { return }
            s.lastFire = now
            sessions[trigger.id] = s
            ActionRunner.runShellWithValue(cont.value, value: s.value, delta: percent, store: store, name: name)

        default:
            // Azioni discrete ripetute in base alla distanza percorsa (soglia = beginAmount).
            s.repeatAccum += abs(delta)
            let every = max(trigger.beginAmount, 0.0001)
            if s.repeatAccum >= every {
                s.repeatAccum = 0
                sessions[trigger.id] = s
                ActionRunner.run(gestureId: trigger.gestureId, action: cont, store: store)
            } else {
                sessions[trigger.id] = s
            }
        }
    }

    // MARK: - Volume di sistema

    private static func requestBase(trigger: GestureTrigger, store: GestureStore) {
        guard var s = sessions[trigger.id], !s.baseRequested else { return }
        s.baseRequested = true
        sessions[trigger.id] = s
        if s.trigger.continuousAction?.type == .volumeFollow {
            readVolume { v in
                if var ss = sessions[trigger.id] {
                    ss.volumeBase = v ?? 50
                    ss.value = 50
                    sessions[trigger.id] = ss
                }
            }
        }
        if s.trigger.continuousAction?.type == .brightnessFollow {
            if var ss = sessions[trigger.id] {
                ss.brightnessBase = 8
                ss.value = 50
                sessions[trigger.id] = ss
            }
        }
    }

    private static func readVolume(_ done: @escaping (Int?) -> Void) {
        DispatchQueue.global().async {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            proc.arguments = ["-e", "output volume of (get volume settings)"]
            let pipe = Pipe()
            proc.standardOutput = pipe
            (try? proc.run()) ?? DispatchQueue.main.async { done(nil) }
            proc.waitUntilExit()
            let out = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            let v = Int(out.trimmingCharacters(in: .whitespacesAndNewlines))
            DispatchQueue.main.async { done(v) }
        }
    }

    private static func setVolume(_ v: Int, store: GestureStore, name: String, sessionId: String) {
        if sessions[sessionId]?.appliedVolume == v { return }
        if var s = sessions[sessionId] { s.appliedVolume = v; sessions[sessionId] = s }
        DispatchQueue.global().async {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            proc.arguments = ["-e", "set volume output volume \(v)"]
            try? proc.run()
        }
    }

    // MARK: - Luminosità (tasti 144/145 via System Events)

    private static func nudgeBrightness(to level: Int, store: GestureStore, name: String, sessionId: String) {
        let last = sessions[sessionId]?.appliedBrightness ?? level
        let diff = level - last
        guard diff != 0 else { return }
        if var s = sessions[sessionId] { s.appliedBrightness = level; sessions[sessionId] = s }
        let code = diff > 0 ? 144 : 145
        let n = min(abs(diff), 8)
        DispatchQueue.global().async {
            let cmd = "for i in $(seq 1 \(n)); do /usr/bin/osascript -e 'tell application \"System Events\" to key code \(code)'; done"
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/bin/zsh")
            proc.arguments = ["-lc", cmd]
            try? proc.run()
        }
    }

    // MARK: - Utilità

    private static func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double {
        min(max(v, lo), hi)
    }
    private static func clampInt(_ v: Int, _ lo: Int, _ hi: Int) -> Int {
        min(max(v, lo), hi)
    }
}
