import AppKit
import CMultitouch

/// Callback C: gira sul thread Multitouch, copia i punti e li passa al main.
func tkmFrameCallback(_ points: UnsafePointer<GLDTouchPoint>?,
                      _ count: Int32,
                      _ timestamp: Double,
                      _ context: UnsafeMutableRawPointer?) {
    guard let points, count > 0, count <= 32 else {
        DispatchQueue.main.async { MTGlobalRecognizer.shared.frame(contacts: []) }
        return
    }
    var snap: [(Int32, Double, Double, Float)] = []
    snap.reserveCapacity(Int(count))
    for i in 0..<Int(count) {
        let p = points[i]
        snap.append((p.identifier, Double(p.x), Double(p.y), p.size))
    }
    DispatchQueue.main.async { MTGlobalRecognizer.shared.frame(contacts: snap) }
}

/// Riconoscitore globale stile Glide: legge il trackpad a livello hardware
/// (conte dita VERE, funziona in background senza focus), classifica i gesti
/// discreti al rilascio e alimenta i motori fluidi mentre le dita si muovono.
///
/// Coordinate MT: x 0→1 da sinistra a destra, y 0→1 dal basso verso l'alto
/// (confermato dal codice di Glide: top = y > 1−margine).
final class MTGlobalRecognizer {
    static let shared = MTGlobalRecognizer()
    static var isRunning: Bool { shared.running }

    private init() {}

    private var store: GestureStore?
    private var running = false
    private var watchdog: Timer?

    /// Posizioni delle dita a ogni frame (x, y in 0…1 dal basso a sinistra).
    /// Serve alla mappa dal vivo nella finestra; non tocca il riconoscimento.
    var onTouches: (([(Int32, Double, Double)]) -> Void)?

    struct Touch {
        var x, y, sx, sy: Double
        var t0: Double
    }
    private var active: [Int32: Touch] = [:]
    private var maxCount = 0
    private var seqActive = false
    private var startSpread = 0.0
    private var lastSpread = 0.0
    private var spreadPrev = 0.0
    private var startAngle = 0.0
    private var lastAngle = 0.0
    private var anglePrev = 0.0
    private var totalAngleTurn = 0.0
    private var startCX = 0.0
    private var startCY = 0.0
    private var lastCX = 0.0
    private var lastCY = 0.0
    private var lastAvgX = 0.5
    private var firedIds: [String] = []
    private var swipeLocks: [String: String] = [:]
    private var edgeLast: [String: Double] = [:]
    // Strisce laterali 8%: ingresso oltre il 92% / sotto l'8%, permanenza entro il 10%
    private var startInRight = false
    private var startInLeft = false
    private var stayRight = false
    private var stayLeft = false

    private var surfaceW = 150.0  // mm, aggiornati dal device se disponibile
    private var surfaceH = 95.0

    // Soglie discrete (unità: 1000 = larghezza trackpad)
    private let swipeMin: Double = 120
    private let tapMaxMove: Double = 40
    private let tapMaxTime: Double = 0.4
    private let pinchMinRatio: Double = 0.15
    private let rotateMinDeg: Double = 15

    // MARK: - Avvio

    /// Ferma il riconoscitore globale e libera il device.
    func stop() {
        guard running else { return }
        running = false
        watchdog?.invalidate()
        watchdog = nil
        GLDTStop()
        store?.note("Multitouch globale fermato.")
        store = nil
    }

    @discardableResult
    func start(store: GestureStore) -> Bool {
        guard !running else { return true }
        guard GLDTIsAvailable() else {
            store.note("Multitouch diretto non disponibile: uso il rilevamento standard.")
            return false
        }
        self.store = store
        GLDTSetMinimumContactCount(1)
        guard GLDTStart(tkmFrameCallback, nil) else {
            store.note("Multitouch: avvio fallito (stato \(GLDTGetLastStartStatus())). Uso il rilevamento standard.")
            return false
        }
        running = true
        var w = 0.0, h = 0.0
        if GLDTGetSurfaceDimensions(&w, &h), w > 0, h > 0 {
            surfaceW = w; surfaceH = h
        }
        store.note("Multitouch globale ATTIVO (conte dita vere, anche in background).")
        watchdog = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            self?.checkHealth()
        }
        return true
    }

    private func checkHealth() {
        guard running else { return }
        if !GLDTIsDeviceRunning() {
            // Tipico dopo sleep/wake: ricostruisci il device (come fa Glide).
            GLDTStop()
            if GLDTStart(tkmFrameCallback, nil) {
                store?.note("Multitouch: device ricostruito dopo stop.")
            } else {
                running = false
                store?.note("Multitouch perso: uso il rilevamento standard.")
            }
        }
    }

    // MARK: - Frame

    func frame(contacts snap: [(Int32, Double, Double, Float)]) {
        guard running else { return }
        onTouches?(snap.map { ($0.0, $0.1, $0.2) })
        guard let store else { return }
        if snap.isEmpty {
            if seqActive { finishSequence(store: store) }
            return
        }
        let justStarted = !seqActive
        if justStarted {
            seqActive = true
            maxCount = 0
            firedIds = []
            swipeLocks = [:]
            edgeLast = [:]
        }
        var seen = Set<Int32>()
        let now = Date().timeIntervalSince1970
        for (id, x, y, _) in snap {
            seen.insert(id)
            if var t = active[id] { t.x = x; t.y = y; active[id] = t }
            else { active[id] = Touch(x: x, y: y, sx: x, sy: y, t0: now) }
        }
        for id in active.keys where !seen.contains(id) { active.removeValue(forKey: id) }

        let xs = active.values.map { $0.x }
        if justStarted {
            startInRight = xs.allSatisfy { $0 > 0.92 }
            startInLeft = xs.allSatisfy { $0 < 0.08 }
            stayRight = startInRight
            stayLeft = startInLeft
        } else {
            if !xs.allSatisfy({ $0 > 0.90 }) { stayRight = false }
            if !xs.allSatisfy({ $0 < 0.10 }) { stayLeft = false }
        }

        let c = centroid()
        lastAvgX = c.x
        let spread = spreadAround(cx: c.x, cy: c.y)
        let angle = meanAngle(cx: c.x, cy: c.y)

        if justStarted || active.count > maxCount {
            // Nuova sequenza o nuovo dito: ri-aggancia i riferimenti
            maxCount = max(maxCount, active.count)
            startSpread = spread; lastSpread = spread; spreadPrev = spread
            startAngle = angle; lastAngle = angle; anglePrev = angle
            totalAngleTurn = 0
            startCX = c.x; startCY = c.y; lastCX = c.x; lastCY = c.y
            return
        }
        guard active.count == maxCount, maxCount > 0 else {
            // Dito in transizione (via o in arrivo): ignora il frame
            return
        }
        var dA = angle - lastAngle
        while dA > 180 { dA -= 360 }
        while dA < -180 { dA += 360 }
        totalAngleTurn += dA
        lastAngle = angle
        lastSpread = spread
        feedContinuous(store: store, cx: c.x, cy: c.y)
        lastCX = c.x; lastCY = c.y
    }

    private func centroid() -> (x: Double, y: Double) {
        guard !active.isEmpty else { return (0, 0) }
        let n = Double(active.count)
        return (active.values.map { $0.x }.reduce(0, +) / n,
                active.values.map { $0.y }.reduce(0, +) / n)
    }

    private func spreadAround(cx: Double, cy: Double) -> Double {
        guard !active.isEmpty else { return 0 }
        let n = Double(active.count)
        return active.values.map { hypot($0.x - cx, $0.y - cy) }.reduce(0, +) / n
    }

    private func meanAngle(cx: Double, cy: Double) -> Double {
        guard !active.isEmpty else { return 0 }
        var sx = 0.0, sy = 0.0
        for t in active.values {
            let a = atan2(t.y - cy, t.x - cx) * 180 / .pi
            sx += cos(a * .pi / 180); sy += sin(a * .pi / 180)
        }
        return atan2(sy, sx) * 180 / .pi
    }

    // MARK: - Motori fluidi

    private func feedContinuous(store: GestureStore, cx: Double, cy: Double) {
        let n = active.count
        // Swipe continui: spostamento centroide (1000 = larghezza trackpad)
        if n >= 3, n <= 5 {
            let dx = (cx - lastCX) * 1000, dy = (cy - lastCY) * 1000
            for t in store.enabledTriggers(for: "swipe_cont_\(n)f") {
                let d: Double
                switch t.axis {
                case "vertical": d = dy
                case "horizontal": d = dx
                default:
                    if let lock = swipeLocks[t.id] {
                        d = (lock == "vertical") ? dy : dx
                    } else if abs(dx) < 0.5, abs(dy) < 0.5 {
                        continue
                    } else {
                        let chosen = abs(dx) > abs(dy) ? "horizontal" : "vertical"
                        swipeLocks[t.id] = chosen
                        d = (chosen == "vertical") ? dy : dx
                    }
                }
                if d != 0 { ContinuousEngine.update(trigger: t, delta: d, store: store) }
            }
        }
        // Pinch continuo: variazione relativa dello spread (come magnification)
        if n == 2, startSpread > 0.0001 {
            let dRel = (lastSpread - spreadPrev) / startSpread
            spreadPrev = lastSpread
            if dRel != 0 {
                for t in store.enabledTriggers(for: "pinch_cont") {
                    ContinuousEngine.update(trigger: t, delta: dRel, store: store)
                }
            }
        }
        // Rotazione continua: gradi incrementali (y su → antiorario positivo)
        if n == 2 {
            let dDeg = lastAngle - anglePrev
            anglePrev = lastAngle
            if dDeg != 0 {
                for t in store.enabledTriggers(for: "rotate_cont") {
                    ContinuousEngine.update(trigger: t, delta: dDeg, store: store)
                }
            }
        }
        feedEdges(store: store)
    }

    /// Edge slider REALI in millimetri (come Glide: ingresso sul bordo fisico esterno).
    private func feedEdges(store: GestureStore) {
        let ids = ["edge_1f_left", "edge_1f_right", "edge_1f_top", "edge_1f_bottom",
                   "edge_2f_left", "edge_2f_right", "edge_2f_top", "edge_2f_bottom"]
        for gid in ids {
            let triggers = store.enabledTriggers(for: gid)
            if triggers.isEmpty { continue }
            let parts = gid.split(separator: "_")
            guard parts.count == 3, let need = Int(parts[1].dropFirst()) else { continue }
            let edge = String(parts[2])
            guard active.count == need else {
                for t in triggers { ContinuousEngine.reset(triggerId: t.id); edgeLast.removeValue(forKey: t.id) }
                continue
            }
            let pts = active.values.map {
                (x: $0.x * surfaceW, y: $0.y * surfaceH, sx: $0.sx * surfaceW, sy: $0.sy * surfaceH)
            }
            let entered = pts.contains { inRim($0.sx, $0.sy, edge: edge, mm: 10) }
            let stayBand = need == 1 ? 14.0 : 17.0
            let inside = pts.allSatisfy { inRim($0.x, $0.y, edge: edge, mm: stayBand) }
            guard entered, inside else {
                for t in triggers { ContinuousEngine.reset(triggerId: t.id); edgeLast.removeValue(forKey: t.id) }
                continue
            }
            let horizontal = (edge == "top" || edge == "bottom")
            let total = pts.map { horizontal ? $0.x : $0.y }.reduce(0, +) / Double(pts.count)
            for t in triggers {
                if let last = edgeLast[t.id] {
                    edgeLast[t.id] = total
                    let d = total - last
                    if d != 0 { ContinuousEngine.update(trigger: t, delta: d, store: store) }
                } else {
                    edgeLast[t.id] = total
                    ContinuousEngine.update(trigger: t, delta: 0, store: store)
                }
            }
        }
    }

    /// Dentro la fascia `mm` millimetri dal bordo fisico.
    private func inRim(_ x: Double, _ y: Double, edge: String, mm: Double) -> Bool {
        switch edge {
        case "left": return x < mm
        case "right": return surfaceW - x < mm
        case "top": return surfaceH - y < mm
        case "bottom": return y < mm
        default: return false
        }
    }

    // MARK: - Classificazione al rilascio

    private func finishSequence(store: GestureStore) {
        let n = maxCount
        let moveX = (lastCX - startCX) * 1000
        let moveY = (lastCY - startCY) * 1000
        let move = hypot(moveX, moveY)
        let now = Date().timeIntervalSince1970
        let t0 = active.values.map { $0.t0 }.min() ?? now
        let duration = now - t0
        let spreadRatio = startSpread > 0.0001 ? (lastSpread - startSpread) / startSpread : 0
        let turn = totalAngleTurn
        let avgX = lastAvgX

        seqActive = false
        active = [:]
        startSpread = 0; spreadPrev = 0; anglePrev = 0
        edgeLast = [:]
        swipeLocks = [:]

        guard store.masterEnabled else {
            ContinuousEngine.finishAll(store: store)
            return
        }
        if n == 1 {
            // Slide verticale sulle strisce laterali (8%): bordo dx = brani, sx = volume.
            // Dito in su = moveY > 0 (y cresce verso l'alto).
            let side: String? = (startInRight && stayRight) ? "right"
                : ((startInLeft && stayLeft) ? "left" : nil)
            if let side, abs(moveY) > 120, abs(moveY) > 2 * abs(moveX) {
                let id = moveY > 0 ? "edge_swipe_up_\(side)" : "edge_swipe_down_\(side)"
                let fired = TriggerDispatcher.fire(store: store, gestureId: id,
                    detail: "MT bordo \(side)")
                firedIds += fired
                if fired.isEmpty { hintMissingEdgeTrigger(store: store, gestureId: id) }
            }
        } else if n >= 2 {
            if abs(spreadRatio) > pinchMinRatio, n <= 5 {
                // Pinch con conte dita VERE (negativo = dita unite = chiudi)
                let dir = spreadRatio < 0 ? "in" : "out"
                let id = n == 2 ? "pinch_\(dir)" : "pinch_\(dir)_\(min(n, 5))f"
                firedIds += TriggerDispatcher.fire(store: store, gestureId: id,
                    detail: String(format: "MT %d dita", n))
            } else if abs(turn) > rotateMinDeg, n == 2 {
                let id = turn > 0 ? "rotate_ccw" : "rotate_cw"
                firedIds += TriggerDispatcher.fire(store: store, gestureId: id,
                    detail: String(format: "MT %.0f°", turn))
            } else if move > swipeMin, n >= 3, n <= 5 {
                // y cresce verso l'alto (come Glide: atan2(dy,dx)=90° → swipeUp),
                // quindi dito in su = moveY > 0 = swipe_up.
                let id: String
                if abs(moveX) > abs(moveY) {
                    id = moveX < 0 ? "swipe_left_\(n)f" : "swipe_right_\(n)f"
                } else {
                    id = moveY > 0 ? "swipe_up_\(n)f" : "swipe_down_\(n)f"
                }
                if TrackpadGesture.byId(id) != nil {
                    firedIds += TriggerDispatcher.fire(store: store, gestureId: id,
                        detail: String(format: "MT %d dita", n))
                }
            } else if duration < tapMaxTime, move < tapMaxMove {
                fireTapFamily(store: store, n: min(n, 5), avgX: avgX)
            }
        }
        TriggerDispatcher.lift(store: store, firedTriggerIds: firedIds)
        firedIds = []
    }

    private var lastEdgeHint = Date.distantPast

    /// Lo slide sul bordo c'è ma nessun trigger lo usa: guida l'utente (throttled).
    private func hintMissingEdgeTrigger(store: GestureStore, gestureId: String) {
        guard Date().timeIntervalSince(lastEdgeHint) > 20 else { return }
        lastEdgeHint = Date()
        let name = TrackpadGesture.byId(gestureId)?.name ?? gestureId
        store.note("Slide \(name) rilevato ma senza trigger: premi 🎵 Preset bordi o aggiungilo con ＋.")
    }

    private func fireTapFamily(store: GestureStore, n: Int, avgX: Double) {
        if n == 2 {
            let id = avgX < 0.5 ? "tiptap_left_2f" : "tiptap_right_2f"
            firedIds += TriggerDispatcher.fire(store: store, gestureId: id, detail: "MT tap")
            firedIds += TriggerDispatcher.fire(store: store, gestureId: "tap_2f", detail: "MT tap")
        } else if n == 3 {
            firedIds += TriggerDispatcher.fire(store: store, gestureId: "tap_3f", detail: "MT tap 3 dita")
            firedIds += TriggerDispatcher.fire(store: store, gestureId: "tiptap_3f", detail: "MT tap 3 dita")
            firedIds += TriggerDispatcher.fire(store: store, gestureId: "click_3f", detail: "MT tap deciso")
        } else if n == 4 {
            firedIds += TriggerDispatcher.fire(store: store, gestureId: "tap_4f", detail: "MT tap 4 dita")
            firedIds += TriggerDispatcher.fire(store: store, gestureId: "click_4f", detail: "MT tap deciso")
        } else if n >= 5 {
            firedIds += TriggerDispatcher.fire(store: store, gestureId: "tap_5f", detail: "MT tap \(n) dita")
            firedIds += TriggerDispatcher.fire(store: store, gestureId: "click_5f", detail: "MT tap deciso")
        }
    }
}
