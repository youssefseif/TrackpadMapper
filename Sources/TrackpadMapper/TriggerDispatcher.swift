import Foundation

/// Punto unico di esecuzione: usato sia dal riquadro NSEvent sia dal
/// riconoscitore globale Multitouch. Registra nel log ed esegue i trigger
/// attivi dell'utente, restituendo gli id trigger scattati (per le releaseAction).
enum TriggerDispatcher {
    @discardableResult
    static func fire(store: GestureStore, gestureId id: String, detail: String = "") -> [String] {
        let list = store.enabledTriggers(for: id)
        store.detected(id, detail: detail, active: !list.isEmpty)
        for t in list {
            ActionRunner.run(gestureId: id, action: t.action, store: store)
        }
        return list.map { $0.id }
    }

    /// Ultimo dito alzato: releaseAction dei trigger scattati + end dei fluidi.
    static func lift(store: GestureStore, firedTriggerIds: [String]) {
        for id in firedTriggerIds {
            if let t = store.trigger(id: id),
               let rel = t.releaseAction, rel.type != .none,
               store.masterEnabled, t.enabled {
                store.note("\(t.displayName()) → rilascio: \(rel.summary)")
                ActionRunner.run(gestureId: t.gestureId, action: rel, store: store)
            }
        }
        ContinuousEngine.finishAll(store: store)
    }
}
