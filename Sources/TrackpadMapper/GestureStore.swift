import Foundation

/// Store v2: NESSUNA lista predefinita. L'utente aggiunge i trigger che vuole con ＋.
/// I trigger sono persistiti in UserDefaults (chiave v2: le vecchie mappe v1 vengono ignorate).
final class GestureStore {
    var triggers: [GestureTrigger] = [] { didSet { notify(); save() } }
    var masterEnabled: Bool = true { didSet { notify(); save() } }
    var lastDetectedId: String? = nil
    var lastDetectedAt: Date = Date()
    var log: [String] = ["Lista vuota — premi ＋ Aggiungi gesto e scegli i gesti che vuoi mappare."]

    var onChange: (() -> Void)? = nil

    private let triggersKey = "trackpadmapper.triggers.v2"
    private let masterKey = "trackpadmapper.master.v1"
    private let edgePresetKey = "trackpadmapper.edgepreset.v2"
    private let launchpadPresetKey = "trackpadmapper.launchpadpreset.v3"

    init() {
        load()
        ensureEdgePresetOnce()
        ensureLaunchpadPresetOnce()
    }

    /// Collega MioLaunchpad: 4 o 5 dita in GIÙ lo aprono, 4 o 5 dita in SU lo chiudono.
    /// Aggiunta UNA volta sola, solo se quei gesti sono ancora liberi.
    private func ensureLaunchpadPresetOnce() {
        guard UserDefaults.standard.object(forKey: launchpadPresetKey) == nil else { return }
        UserDefaults.standard.set(true, forKey: launchpadPresetKey)
        let app = "/Users/youssef/Desktop/MioLaunchpad.app"
        // Preset opzionale: solo se l'app Launchpad è presente su questo Mac.
        guard FileManager.default.fileExists(atPath: app) else { return }
        let quit = "tell application \"MioLaunchpad\" to quit"
        let defs: [(String, GestureActionType, String, String)] = [
            ("swipe_down_4f", .openApp, app,
             "4 dita ↓ → apri MioLaunchpad"),
            ("swipe_up_4f", .appleScript, quit,
             "4 dita ↑ → chiudi MioLaunchpad"),
            ("swipe_down_5f", .openApp, app,
             "5 dita ↓ → apri MioLaunchpad"),
            ("swipe_up_5f", .appleScript, quit,
             "5 dita ↑ → chiudi MioLaunchpad"),
        ]
        var added = 0
        var repaired = 0
        for (gid, ty, val, name) in defs {
            if let i = triggers.firstIndex(where: { $0.gestureId == gid }) {
                // Ripara il vecchio trigger rotto: killall col percorso non matcha
                // mai il processo (si chiama "MioLaunchpad", non col path intero).
                if gid.hasPrefix("swipe_up")
                    && triggers[i].action.value.contains("killall")
                    && triggers[i].action.value.contains("MioLaunchpad") {
                    triggers[i].action = .init(type: ty, value: val)
                    triggers[i].customName = name
                    repaired += 1
                }
                continue
            }
            var t = GestureTrigger.make(gestureId: gid)
            t.customName = name
            t.action = .init(type: ty, value: val)
            triggers.append(t)
            added += 1
        }
        if added > 0 {
            log.insert("\(Self.time()) ℹ️ MioLaunchpad collegato 🚀: 4 e 5 dita ↓ aprono, 4 e 5 dita ↑ chiudono.", at: 0)
            save()
        }
        if repaired > 0 {
            log.insert("\(Self.time()) ℹ️ Chiusura MioLaunchpad riparata 🔧 (killall → quit pulito).", at: 0)
            save()
        }
    }

    /// Bordo destro = brani, bordo sinistro = volume.
    private static let edgePresetDefs: [(gid: String, type: GestureActionType, value: String, name: String)] = [
        ("edge_swipe_up_right", .mediaNext, "", "Bordo dx ↑ → brano successivo"),
        ("edge_swipe_down_right", .mediaPrev, "", "Bordo dx ↓ → brano precedente"),
        ("edge_swipe_up_left", .volumeUp, "", "Bordo sx ↑ → alza volume"),
        ("edge_swipe_down_left", .volumeDown, "", "Bordo sx ↓ → abbassa volume"),
    ]

    /// Aggiunge i bordi mancanti e converte i vecchi segnaposto del bordo
    /// sinistro (notifica "personalizzami") in volume. Non tocca gli altri trigger.
    @discardableResult
    func applyEdgePreset() -> (added: Int, updated: Int) {
        var list = triggers
        var added = 0, updated = 0
        for d in Self.edgePresetDefs {
            if let i = list.firstIndex(where: { $0.gestureId == d.gid }) {
                let placeholder = list[i].action.type == .notification
                    && list[i].action.value.contains("cambiala nel riquadro 2")
                if placeholder {
                    list[i].action = .init(type: d.type, value: d.value)
                    list[i].customName = d.name
                    updated += 1
                }
                continue
            }
            var t = GestureTrigger.make(gestureId: d.gid)
            t.customName = d.name
            t.action = .init(type: d.type, value: d.value)
            list.append(t)
            added += 1
        }
        if added > 0 || updated > 0 { triggers = list }
        return (added, updated)
    }

    /// Applica il preset bordi UNA volta sola all'avvio.
    private func ensureEdgePresetOnce() {
        guard UserDefaults.standard.object(forKey: edgePresetKey) == nil else { return }
        UserDefaults.standard.set(true, forKey: edgePresetKey)
        let r = applyEdgePreset()
        if r.added > 0 || r.updated > 0 {
            log.insert("\(Self.time()) ℹ️ Bordi mappati 🎵: dx = brani, sx = volume.", at: 0)
            save()
        }
    }

    func notify() { DispatchQueue.main.async { self.onChange?() } }

    // MARK: - Trigger dell'utente

    func addTrigger(gestureId: String) {
        var t = GestureTrigger.make(gestureId: gestureId)
        // Evita nomi doppi identici: numera i duplicati
        let same = triggers.filter { $0.gestureId == gestureId }.count
        if same > 0 { t.customName = "\(t.displayName()) \(same + 1)" }
        triggers.append(t)
        note("Aggiunto: \(t.displayName()) — scegli l'azione nel riquadro 2.")
        notify(); save()
    }

    func deleteTrigger(id: String) {
        if let t = trigger(id: id) { note("Eliminato: \(t.displayName()).") }
        triggers.removeAll { $0.id == id }
        notify(); save()
    }

    func trigger(id: String) -> GestureTrigger? {
        triggers.first { $0.id == id }
    }

    func update(_ t: GestureTrigger) {
        if let i = triggers.firstIndex(where: { $0.id == t.id }) {
            triggers[i] = t
            notify(); save()
        }
    }

    /// Trigger attivi per un gesto (possono essere più di uno, es. swipe discreto + continuo).
    func enabledTriggers(for gestureId: String) -> [GestureTrigger] {
        guard masterEnabled else { return [] }
        return triggers.filter { $0.gestureId == gestureId && $0.enabled }
    }

    func fermiTutti() {
        for i in triggers.indices { triggers[i].enabled = false }
        note("Tutti i gesti fermati ⛔"); notify(); save()
    }

    func attivaTutti() {
        for i in triggers.indices { triggers[i].enabled = true }
        note("Tutti i gesti riattivati ✅"); notify(); save()
    }

    // MARK: - Log

    func detected(_ id: String, detail: String = "", active: Bool = true) {
        DispatchQueue.main.async {
            self.lastDetectedId = id
            self.lastDetectedAt = Date()
            let name = TrackpadGesture.byId(id)?.name ?? id
            let stato = active ? "✅" : "⛔ FERMO"
            self.log.insert("\(Self.time()) \(stato) \(name) \(detail)", at: 0)
            if self.log.count > 150 { self.log.removeLast(self.log.count - 150) }
            self.onChange?()
        }
    }

    func note(_ text: String) {
        DispatchQueue.main.async {
            self.log.insert("\(Self.time()) ℹ️ \(text)", at: 0)
            self.onChange?()
        }
    }

    // MARK: - Persistenza

    private func save() {
        if let d = try? JSONEncoder().encode(triggers) {
            UserDefaults.standard.set(d, forKey: triggersKey)
        }
        UserDefaults.standard.set(masterEnabled, forKey: masterKey)
    }

    private func load() {
        if let d = UserDefaults.standard.data(forKey: triggersKey),
           let t = try? JSONDecoder().decode([GestureTrigger].self, from: d) {
            triggers = t
        }
        masterEnabled = UserDefaults.standard.object(forKey: masterKey) as? Bool ?? true
    }

    static func time() -> String {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss.SSS"
        return f.string(from: Date())
    }

    func exportJSON() -> String {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        let d = (try? enc.encode(triggers)) ?? Data()
        return String(data: d, encoding: .utf8) ?? "[]"
    }
}
