import AppKit

/// Riquadro viola di test + fallback di rilevamento.
///
/// Quando il riconoscitore globale Multitouch è attivo (conte dita vere, anche
/// in background), questa view NON classifica più nulla — evita i doppi scatti —
/// e resta solo ciò che il Multitouch non vede: swipe a 2 dita, smart zoom,
/// Force Touch, scroll a 2 dita e il contatore dita. Se il Multitouch non è
/// disponibile, la view torna al rilevamento completo (fallback).
final class TrackpadView: NSView {
    var store: GestureStore?
    private var magAccum: CGFloat = 0
    private var rotAccum: CGFloat = 0
    private var touchCount = 0
    private var touchBeganAt = Date()
    var onFire: ((String) -> Void)? = nil
    var onTouchCount: ((Int) -> Void)? = nil

    private var firedTriggerIds: [String] = []
    private var swipeLocks: [String: String] = [:]
    private var edgeStarts: [Int: NSPoint] = [:]

    private var mtActive: Bool { MTGlobalRecognizer.isRunning }

    // Mappa dal vivo: un pallino per ogni dito, in coordinate 0…1.
    private var dots: [(x: CGFloat, y: CGFloat)] = []
    private var shownCount = 0

    override var acceptsFirstResponder: Bool { true }

    /// Posizioni delle dita dal riconoscitore globale.
    func setLiveTouches(_ pts: [(x: CGFloat, y: CGFloat)]) {
        setDots(pts)
        reportTouchCount(dots.count)
    }

    private func setDots(_ pts: [(x: CGFloat, y: CGFloat)]) {
        dots = pts.map { (min(max($0.x, 0), 1), min(max($0.y, 0), 1)) }
        needsDisplay = true
    }

    /// Aggiorna l'etichetta del conteggio solo quando cambia.
    private func reportTouchCount(_ n: Int) {
        guard n != shownCount else { return }
        shownCount = n
        onTouchCount?(n)
    }

    private func updateDots(_ touching: Set<NSTouch>) {
        guard !mtActive else { return }
        setDots(touching.map { ($0.normalizedPosition.x, $0.normalizedPosition.y) })
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        effectiveAppearance.performAsCurrentDrawingAppearance {
            // Mini trackpad in proporzione (circa 1,5 : 1), centrato nel riquadro.
            let h = min(bounds.height - 16, 140)
            let w = min(bounds.width - 24, h * 1.5)
            let map = NSRect(x: bounds.midX - w / 2, y: bounds.midY - h / 2, width: w, height: h)
            let outline = NSBezierPath(roundedRect: map, xRadius: 10, yRadius: 10)
            Theme.stroke.setFill()
            outline.fill()
            Theme.bg.withAlphaComponent(0.55).setFill()
            NSBezierPath(roundedRect: map.insetBy(dx: 1, dy: 1), xRadius: 9, yRadius: 9).fill()
            Theme.stroke.setStroke()
            outline.lineWidth = 1
            outline.stroke()

            let r: CGFloat = 10
            for d in dots {
                let p = NSPoint(x: map.minX + d.x * map.width, y: map.minY + d.y * map.height)
                let c = NSRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
                Theme.accent.withAlphaComponent(0.20).setFill()
                NSBezierPath(ovalIn: c).fill()
                Theme.accent.setStroke()
                let ring = NSBezierPath(ovalIn: c.insetBy(dx: 1.5, dy: 1.5))
                ring.lineWidth = 2
                ring.stroke()
            }
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyTheme()
        needsDisplay = true
    }

    /// Colori del riquadro adatti a Chiaro e Scuro.
    func applyTheme() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = Theme.lift.cgColor
            layer?.borderColor = Theme.stroke.cgColor
        }
        layer?.cornerRadius = 10
        layer?.borderWidth = 1
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
    }

    // MARK: - Pinch / rotazione (solo fallback: con MT attivo li vede il globale)

    override func magnify(with event: NSEvent) {
        guard let store, !mtActive else { return }
        magAccum += event.magnification
        if abs(magAccum) > 0.12 {
            let dir = magAccum > 0 ? "out" : "in"
            let n = min(max(touchCount, 2), 5)
            var id = n == 2 ? "pinch_\(dir)" : "pinch_\(dir)_\(n)f"
            if TrackpadGesture.byId(id) == nil { id = "pinch_\(dir)" }
            fire(id, detail: String(format: "mag %.2f (%d dita stim.)", event.magnification, n))
            magAccum = 0
        }
        for t in store.enabledTriggers(for: "pinch_cont") {
            ContinuousEngine.update(trigger: t, delta: Double(event.magnification), store: store)
        }
    }

    override func rotate(with event: NSEvent) {
        guard !mtActive else { return }
        rotAccum += CGFloat(event.rotation)
        if abs(rotAccum) > 6 {
            let id = rotAccum > 0 ? "rotate_ccw" : "rotate_cw"
            fire(id, detail: String(format: "%.0f°", event.rotation))
            rotAccum = 0
        }
        if let store {
            for t in store.enabledTriggers(for: "rotate_cont") {
                ContinuousEngine.update(trigger: t, delta: Double(event.rotation), store: store)
            }
        }
    }

    // MARK: - Swipe (2 dita sempre; 3+ solo in fallback)

    override func swipe(with event: NSEvent) {
        let dx = event.deltaX, dy = event.deltaY
        var fingers = touchCount >= 3 ? 3 : 2
        if mtActive { fingers = 2 }  // 3+ dita le classifica il globale
        var id: String
        if abs(dx) > abs(dy) {
            id = dx < 0 ? "swipe_left_\(fingers)f" : "swipe_right_\(fingers)f"
        } else {
            id = dy < 0 ? "swipe_up_\(fingers)f" : "swipe_down_\(fingers)f"
        }
        if TrackpadGesture.byId(id) == nil {
            id = id.replacingOccurrences(of: "_3f", with: "_2f").replacingOccurrences(of: "_4f", with: "_2f")
        }
        fire(id, detail: "swipe dx \(Int(dx)) dy \(Int(dy))")
    }

    override func scrollWheel(with event: NSEvent) {
        guard let store else { return }
        if !mtActive, touchCount >= 3 {
            let n = min(touchCount, 5)
            for t in store.enabledTriggers(for: "swipe_cont_\(n)f") {
                let d = axisDelta(t: t, dx: Double(event.deltaX), dy: Double(event.deltaY))
                ContinuousEngine.update(trigger: t, delta: d, store: store)
            }
        } else if event.phase == .began {
            fire("scroll_2f", detail: "inizio scroll")
        }
    }

    private func axisDelta(t: GestureTrigger, dx: Double, dy: Double) -> Double {
        let m = -dy
        switch t.axis {
        case "vertical": return m
        case "horizontal": return dx
        default:
            let lock = swipeLocks[t.id]
            if lock == "vertical" { return m }
            if lock == "horizontal" { return dx }
            if abs(dx) < 0.5 && abs(m) < 0.5 { return 0 }
            let chosen = abs(dx) > abs(m) ? "horizontal" : "vertical"
            swipeLocks[t.id] = chosen
            return chosen == "horizontal" ? dx : m
        }
    }

    // MARK: - Smart zoom / Force touch (il Multitouch non li vede: sempre attivi)

    override func smartMagnify(with event: NSEvent) {
        fire("smart_zoom", detail: "doppio tocco")
    }

    override func pressureChange(with event: NSEvent) {
        if event.stage == 2 {
            fire("force_touch", detail: "pressione")
        }
    }

    // MARK: - Tocchi (classificazione solo in fallback)

    override func touchesBegan(with event: NSEvent) {
        let touching = event.touches(matching: .touching, in: self)
        if touchCount == 0 {
            firedTriggerIds = []
            swipeLocks = [:]
            edgeStarts = [:]
            magAccum = 0
            rotAccum = 0
            edgeLast = [:]
        }
        touchCount = touching.count
        touchBeganAt = Date()
        for t in touching { edgeStarts[t.identity.hash] = t.normalizedPosition }
        updateDots(touching)
        if !mtActive { reportTouchCount(touchCount) }
    }

    override func touchesMoved(with event: NSEvent) {
        let touching = event.touches(matching: .touching, in: self)
        if touching.count > 0 { touchCount = touching.count }
        updateDots(touching)
        if !mtActive { reportTouchCount(touchCount) }
        guard let store, !mtActive else { return }
        evaluateEdgeSlides(touching: touching, store: store)
    }

    override func touchesEnded(with event: NSEvent) {
        guard let store else { return }
        let touching = event.touches(matching: .touching, in: self)
        let remaining = touching.count
        touchCount = remaining
        updateDots(touching)
        if !mtActive { reportTouchCount(remaining) }
        guard !mtActive else { return }  // classifica il globale

        let duration = Date().timeIntervalSince(touchBeganAt)
        let all = event.touches(matching: .any, in: self)
        let n = max(touchCount, all.count)

        if duration < 0.4 {
            if n == 2 {
                let xs = all.map { $0.normalizedPosition.x }
                let avgX = xs.isEmpty ? 0.5 : xs.reduce(0, +) / CGFloat(xs.count)
                fire(avgX < 0.5 ? "tiptap_left_2f" : "tiptap_right_2f",
                     detail: String(format: "tiptap x %.2f", avgX))
                fire("tap_2f", detail: "tocco")
            } else if n == 3 {
                fire("tap_3f", detail: "tocco 3 dita")
                fire("tiptap_3f", detail: "tocco 3 dita")
                fire("click_3f", detail: "tocco deciso")
            } else if n == 4 {
                fire("tap_4f", detail: "tocco 4 dita")
                fire("click_4f", detail: "tocco deciso")
            } else if n >= 5 {
                fire("tap_5f", detail: "tocco \(n) dita")
                fire("click_5f", detail: "tocco deciso")
            }
        }

        if remaining == 0 {
            TriggerDispatcher.lift(store: store, firedTriggerIds: firedTriggerIds)
            firedTriggerIds = []
            swipeLocks = [:]
            edgeStarts = [:]
        }
    }

    override func touchesCancelled(with event: NSEvent) {
        touchCount = 0
        setDots([])
        if !mtActive { reportTouchCount(0) }
        firedTriggerIds = []
        swipeLocks = [:]
        edgeStarts = [:]
        if let store, !mtActive { ContinuousEngine.finishAll(store: store) }
    }

    // MARK: - Edge slide in fallback (euristica normalizzata)

    private func evaluateEdgeSlides(touching: Set<NSTouch>, store: GestureStore) {
        let ids = ["edge_1f_left", "edge_1f_right", "edge_1f_top", "edge_1f_bottom",
                   "edge_2f_left", "edge_2f_right", "edge_2f_top", "edge_2f_bottom"]
        for gid in ids {
            let triggers = store.enabledTriggers(for: gid)
            guard !triggers.isEmpty else { continue }
            let parts = gid.split(separator: "_")
            guard parts.count == 3, let need = Int(parts[1].dropFirst()) else { continue }
            let edge = String(parts[2])
            guard touching.count == need else {
                for t in triggers { ContinuousEngine.reset(triggerId: t.id) }
                continue
            }
            let currents = touching.map { $0.normalizedPosition }
            let starts = touching.compactMap { edgeStarts[$0.identity.hash] }
            guard starts.count == need else { continue }
            let entered = starts.contains { inEntryBand($0, edge: edge) }
            let stay = need == 1 ? 0.12 : 0.15
            let inside = currents.allSatisfy { inStayBand($0, edge: edge, band: stay) }
            guard entered && inside else {
                for t in triggers { ContinuousEngine.reset(triggerId: t.id) }
                continue
            }
            let d = alongDisplacement(starts: starts, currents: currents, edge: edge) * 1000.0
            for t in triggers {
                edgeProgress(for: t.id, newTotal: d, trigger: t, store: store)
            }
        }
    }

    private var edgeLast: [String: Double] = [:]

    private func edgeProgress(for id: String, newTotal: Double, trigger: GestureTrigger, store: GestureStore) {
        if edgeLast[id] == nil {
            edgeLast[id] = newTotal
            ContinuousEngine.update(trigger: trigger, delta: 0, store: store)
            return
        }
        let last = edgeLast[id] ?? newTotal
        edgeLast[id] = newTotal
        ContinuousEngine.update(trigger: trigger, delta: newTotal - last, store: store)
    }

    private func inEntryBand(_ p: NSPoint, edge: String) -> Bool {
        switch edge {
        case "left": return p.x < 0.06
        case "right": return p.x > 0.94
        case "top": return p.y > 0.94
        case "bottom": return p.y < 0.06
        default: return false
        }
    }

    private func inStayBand(_ p: NSPoint, edge: String, band: CGFloat) -> Bool {
        switch edge {
        case "left": return p.x < band
        case "right": return p.x > 1 - band
        case "top": return p.y > 1 - band
        case "bottom": return p.y < band
        default: return false
        }
    }

    private func alongDisplacement(starts: [NSPoint], currents: [NSPoint], edge: String) -> CGFloat {
        let horizontal = (edge == "top" || edge == "bottom")
        let s = starts.map { horizontal ? $0.x : $0.y }.reduce(0, +) / CGFloat(starts.count)
        let c = currents.map { horizontal ? $0.x : $0.y }.reduce(0, +) / CGFloat(currents.count)
        return c - s
    }

    // MARK: - Routing

    private func fire(_ id: String, detail: String) {
        guard let store else { return }
        let ids = TriggerDispatcher.fire(store: store, gestureId: id, detail: detail)
        for tid in ids where !firedTriggerIds.contains(tid) { firedTriggerIds.append(tid) }
        onFire?(id)
    }

    func simulate(_ id: String) {
        fire(id, detail: "simulato")
    }
}
