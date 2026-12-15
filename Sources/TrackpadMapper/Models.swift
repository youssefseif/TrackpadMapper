import Foundation

// MARK: - Modello gesti

enum GestureKind: String, Codable, CaseIterable {
    case pinch, rotate, swipe, tap, click, tiptap, scroll, pressure, zoom, fluid, edge
}

struct TrackpadGesture: Identifiable, Hashable {
    let id: String
    let name: String
    let kind: GestureKind
    let fingers: String
    let descriptionIT: String
    let symbol: String

    static let all: [TrackpadGesture] = [
        .init(id: "pinch_in", name: "Pinch chiudi", kind: .pinch, fingers: "2 dita", descriptionIT: "Avvicina pollice e indice (zoom out / chiudi)", symbol: "arrow.down.right.and.arrow.up.left"),
        .init(id: "pinch_out", name: "Pinch apri", kind: .pinch, fingers: "2 dita", descriptionIT: "Allontana pollice e indice (zoom in / apri)", symbol: "arrow.up.left.and.arrow.down.right"),
        .init(id: "pinch_in_3f", name: "Pinch chiudi 3 dita", kind: .pinch, fingers: "3 dita", descriptionIT: "Stringi tre dita verso l'interno", symbol: "arrow.down.right.and.arrow.up.left"),
        .init(id: "pinch_out_3f", name: "Pinch apri 3 dita", kind: .pinch, fingers: "3 dita", descriptionIT: "Allarga tre dita verso l'esterno", symbol: "arrow.up.left.and.arrow.down.right"),
        .init(id: "pinch_in_4f", name: "Pinch chiudi 4 dita", kind: .pinch, fingers: "4 dita", descriptionIT: "Stringi quattro dita verso l'interno", symbol: "arrow.down.right.and.arrow.up.left"),
        .init(id: "pinch_out_4f", name: "Pinch apri 4 dita", kind: .pinch, fingers: "4 dita", descriptionIT: "Allarga quattro dita verso l'esterno", symbol: "arrow.up.left.and.arrow.down.right"),
        .init(id: "pinch_in_5f", name: "Pinch chiudi 5 dita", kind: .pinch, fingers: "5 dita", descriptionIT: "Stringi tutta la mano (chiudi / mostra desktop)", symbol: "arrow.down.right.and.arrow.up.left"),
        .init(id: "pinch_out_5f", name: "Pinch apri 5 dita", kind: .pinch, fingers: "5 dita", descriptionIT: "Allarga tutta la mano (apri / Mission Control)", symbol: "arrow.up.left.and.arrow.down.right"),
        .init(id: "rotate_cw", name: "Ruota oraria", kind: .rotate, fingers: "2 dita", descriptionIT: "Ruota le due dita in senso orario", symbol: "rotate.right"),
        .init(id: "rotate_ccw", name: "Ruota antioraria", kind: .rotate, fingers: "2 dita", descriptionIT: "Ruota le due dita in senso antiorario", symbol: "rotate.left"),
        .init(id: "swipe_left_2f", name: "Swipe ← 2 dita", kind: .swipe, fingers: "2 dita", descriptionIT: "Trascina due dita a sinistra (di solito indietro nel browser)", symbol: "arrow.left"),
        .init(id: "swipe_right_2f", name: "Swipe → 2 dita", kind: .swipe, fingers: "2 dita", descriptionIT: "Trascina due dita a destra", symbol: "arrow.right"),
        .init(id: "swipe_up_2f", name: "Swipe ↑ 2 dita", kind: .swipe, fingers: "2 dita", descriptionIT: "Trascina due dita in alto (scroll/scorciatoie)", symbol: "arrow.up"),
        .init(id: "swipe_down_2f", name: "Swipe ↓ 2 dita", kind: .swipe, fingers: "2 dita", descriptionIT: "Trascina due dita in basso", symbol: "arrow.down"),
        .init(id: "swipe_left_3f", name: "Swipe ← 3 dita", kind: .swipe, fingers: "3 dita", descriptionIT: "Trascina tre dita a sinistra", symbol: "arrow.left.to.line"),
        .init(id: "swipe_right_3f", name: "Swipe → 3 dita", kind: .swipe, fingers: "3 dita", descriptionIT: "Trascina tre dita a destra", symbol: "arrow.right.to.line"),
        .init(id: "swipe_up_3f", name: "Swipe ↑ 3 dita", kind: .swipe, fingers: "3 dita", descriptionIT: "Tre dita in alto (di solito Mission Control)", symbol: "arrow.up.to.line"),
        .init(id: "swipe_down_3f", name: "Swipe ↓ 3 dita", kind: .swipe, fingers: "3 dita", descriptionIT: "Tre dita in basso (di solito App Exposé)", symbol: "arrow.down.to.line"),
        .init(id: "swipe_left_4f", name: "Swipe ← 4 dita", kind: .swipe, fingers: "4 dita", descriptionIT: "Quattro dita a sinistra (cambia desktop/Stage)", symbol: "rectangle.lefthalf.inset.filled.arrow.left"),
        .init(id: "swipe_right_4f", name: "Swipe → 4 dita", kind: .swipe, fingers: "4 dita", descriptionIT: "Quattro dita a destra", symbol: "rectangle.righthalf.inset.filled.arrow.right"),
        .init(id: "tap_2f", name: "Tocca 2 dita", kind: .tap, fingers: "2 dita", descriptionIT: "Tocco secco a due dita (di solito click secondario)", symbol: "hand.tap"),
        .init(id: "tap_3f", name: "Tocca 3 dita", kind: .tap, fingers: "3 dita", descriptionIT: "Tocco a tre dita (di solito Cerca / Lookup)", symbol: "hand.tap.fill"),
        .init(id: "tap_4f", name: "Tocca 4 dita", kind: .tap, fingers: "4 dita", descriptionIT: "Tocco secco a quattro dita", symbol: "hand.tap.fill"),
        .init(id: "tap_5f", name: "Tocca 5 dita", kind: .tap, fingers: "5 dita", descriptionIT: "Tocco a mano piena (es. toggle fullscreen)", symbol: "hand.tap.fill"),
        .init(id: "click_3f", name: "Click 3 dita", kind: .click, fingers: "3 dita", descriptionIT: "Click fisico a tre dita (es. middle-click per CAD)", symbol: "cursorarrow.click"),
        .init(id: "click_4f", name: "Click 4 dita", kind: .click, fingers: "4 dita", descriptionIT: "Click fisico a quattro dita (es. nascondi app)", symbol: "cursorarrow.click"),
        .init(id: "click_5f", name: "Click 5 dita", kind: .click, fingers: "5 dita", descriptionIT: "Click fisico a cinque dita", symbol: "cursorarrow.click"),
        .init(id: "tiptap_left_2f", name: "TipTap ← 2 dita", kind: .tiptap, fingers: "2 dita", descriptionIT: "Un dito fermo + tocco a sinistra (es. tab precedente)", symbol: "arrow.left"),
        .init(id: "tiptap_right_2f", name: "TipTap → 2 dita", kind: .tiptap, fingers: "2 dita", descriptionIT: "Un dito fermo + tocco a destra (es. tab successiva)", symbol: "arrow.right"),
        .init(id: "tiptap_3f", name: "TipTap 3 dita", kind: .tiptap, fingers: "3 dita", descriptionIT: "Due dita ferme + tocco del terzo dito", symbol: "hand.point.up"),
        .init(id: "swipe_up_4f", name: "Swipe ↑ 4 dita", kind: .swipe, fingers: "4 dita", descriptionIT: "Quattro dita in alto", symbol: "arrow.up.to.line"),
        .init(id: "swipe_down_4f", name: "Swipe ↓ 4 dita", kind: .swipe, fingers: "4 dita", descriptionIT: "Quattro dita in basso (es. esci dall'app)", symbol: "arrow.down.to.line"),
        .init(id: "swipe_up_5f", name: "Swipe ↑ 5 dita", kind: .swipe, fingers: "5 dita", descriptionIT: "Cinque dita in alto", symbol: "arrow.up.to.line"),
        .init(id: "swipe_down_5f", name: "Swipe ↓ 5 dita", kind: .swipe, fingers: "5 dita", descriptionIT: "Cinque dita in basso", symbol: "arrow.down.to.line"),
        .init(id: "smart_zoom", name: "Smart zoom", kind: .zoom, fingers: "2 dita", descriptionIT: "Doppio tocco a due dita (zoom intelligente)", symbol: "magnifyingglass"),
        .init(id: "force_touch", name: "Click profondo", kind: .pressure, fingers: "1 dito", descriptionIT: "Premi forte fino al secondo scatto (Force Touch)", symbol: "arrow.down.to.line.compact"),
        .init(id: "scroll_2f", name: "Scorri 2 dita", kind: .scroll, fingers: "2 dita", descriptionIT: "Scorrimento classico verticale/orizzontale", symbol: "rectangle.and.hand.point.up.left"),
        .init(id: "edge_swipe_up_right", name: "Bordo dx ↑", kind: .edge, fingers: "1 dito", descriptionIT: "Striscia in SU sul bordo DESTRO (8% larghezza). Richiede Multitouch globale", symbol: "arrow.up"),
        .init(id: "edge_swipe_down_right", name: "Bordo dx ↓", kind: .edge, fingers: "1 dito", descriptionIT: "Striscia in GIÙ sul bordo DESTRO (8%). Richiede Multitouch globale", symbol: "arrow.down"),
        .init(id: "edge_swipe_up_left", name: "Bordo sx ↑", kind: .edge, fingers: "1 dito", descriptionIT: "Striscia in SU sul bordo SINISTRO (8%): alza il volume", symbol: "arrow.up"),
        .init(id: "edge_swipe_down_left", name: "Bordo sx ↓", kind: .edge, fingers: "1 dito", descriptionIT: "Striscia in GIÙ sul bordo SINISTRO (8%): abbassa il volume", symbol: "arrow.down"),
    ]

    /// Gesti fluidi/continui stile BTT: inviano aggiornamenti mentre le dita si muovono.
    /// Non sono pre-caricati: l'utente li aggiunge con ＋ come gli altri trigger.
    static let fluid: [TrackpadGesture] = [
        .init(id: "swipe_cont_3f", name: "Swipe continuo 3 dita", kind: .fluid, fingers: "3 dita", descriptionIT: "Trascina 3 dita: aggiorna un valore mentre ti muovi (es. volume)", symbol: "hand.draw"),
        .init(id: "swipe_cont_4f", name: "Swipe continuo 4 dita", kind: .fluid, fingers: "4 dita", descriptionIT: "Trascina 4 dita: aggiorna un valore mentre ti muovi", symbol: "hand.draw"),
        .init(id: "swipe_cont_5f", name: "Swipe continuo 5 dita", kind: .fluid, fingers: "5 dita", descriptionIT: "Trascina 5 dita: aggiorna un valore mentre ti muovi", symbol: "hand.draw"),
        .init(id: "pinch_cont", name: "Pinch continuo 2 dita", kind: .fluid, fingers: "2 dita", descriptionIT: "Stringi/allarga: valore continuo (es. volume, zoom). Richiede Zoom in Impostazioni → Trackpad", symbol: "arrow.up.left.and.arrow.down.right"),
        .init(id: "rotate_cont", name: "Rotazione continua 2 dita", kind: .fluid, fingers: "2 dita", descriptionIT: "Ruota: valore continuo. Richiede Rotazione in Impostazioni → Trackpad", symbol: "rotate.right"),
        .init(id: "edge_1f_left", name: "Bordo sx · 1 dito", kind: .fluid, fingers: "1 dito", descriptionIT: "Parti dal bordo sinistro e scivola lungo il bordo", symbol: "sidebar.left"),
        .init(id: "edge_1f_right", name: "Bordo dx · 1 dito", kind: .fluid, fingers: "1 dito", descriptionIT: "Parti dal bordo destro e scivola lungo il bordo", symbol: "sidebar.right"),
        .init(id: "edge_1f_top", name: "Bordo alto · 1 dito", kind: .fluid, fingers: "1 dito", descriptionIT: "Parti dal bordo alto e scivola lungo il bordo", symbol: "menubar.arrow.up.rectangle"),
        .init(id: "edge_1f_bottom", name: "Bordo basso · 1 dito", kind: .fluid, fingers: "1 dito", descriptionIT: "Parti dal bordo basso e scivola lungo il bordo", symbol: "menubar.arrow.down.rectangle"),
        .init(id: "edge_2f_left", name: "Bordo sx · 2 dita", kind: .fluid, fingers: "2 dita", descriptionIT: "Almeno un dito parte dal bordo sx, entrambi scivolano", symbol: "sidebar.left"),
        .init(id: "edge_2f_right", name: "Bordo dx · 2 dita", kind: .fluid, fingers: "2 dita", descriptionIT: "Almeno un dito parte dal bordo dx, entrambi scivolano", symbol: "sidebar.right"),
        .init(id: "edge_2f_top", name: "Bordo alto · 2 dita", kind: .fluid, fingers: "2 dita", descriptionIT: "Almeno un dito parte dal bordo alto, entrambi scivolano", symbol: "menubar.arrow.up.rectangle"),
        .init(id: "edge_2f_bottom", name: "Bordo basso · 2 dita", kind: .fluid, fingers: "2 dita", descriptionIT: "Almeno un dito parte dal bordo basso, entrambi scivolano", symbol: "menubar.arrow.down.rectangle"),
    ]

    /// Tutto il catalogo scegliibile dal menu ＋ (discreti + fluidi)
    static let catalog: [TrackpadGesture] = all + fluid

    static func byId(_ id: String) -> TrackpadGesture? { catalog.first { $0.id == id } }
}

// MARK: - Azioni riprogrammabili (catalogo completo)

enum GestureActionType: String, Codable, CaseIterable {
    case none = "⛔ Fermo (bloccato)"
    case shortcut = "⌨️ Scorciatoia tastiera…"
    case typeText = "✍️ Digita testo…"
    case openURL = "🔗 Apri URL…"
    case openApp = "🚀 Apri app…"
    case openFile = "📁 Apri file/cartella…"
    case shell = "💻 Comando shell…"
    case appleScript = "🍎 AppleScript…"
    case notification = "🔔 Notifica…"
    case say = "🗣️ Leggi ad alta voce…"
    case clickLeft = "🖱️ Click sinistro"
    case clickRight = "🖱️ Click destro"
    case middleClick = "🖱️ Middle-click"
    case middleDown = "🖱️ Middle DOWN (tieni)"
    case middleUp = "🖱️ Middle UP (rilascia)"
    case volumeFollow = "🔊 Volume segue movimento"
    case brightnessFollow = "🔆 Luminosità segue movimento"
    case shellValue = "💻 Shell col valore… ($TRIGGER_VALUE)"
    case doubleClick = "🖱️ Doppio click"
    case copy = "📋 Copia (⌘C)"
    case paste = "📋 Incolla (⌘V)"
    case cut = "✂️ Taglia (⌘X)"
    case undo = "↩️ Annulla (⌘Z)"
    case redo = "↪️ Ripeti (⇧⌘Z)"
    case save = "💾 Salva (⌘S)"
    case selectAll = "🔲 Seleziona tutto (⌘A)"
    case find = "🔍 Cerca (⌘F)"
    case newTab = "🗂️ Nuova scheda (⌘T)"
    case closeTab = "✖️ Chiudi scheda (⌘W)"
    case reopenTab = "📑 Riapri scheda (⇧⌘T)"
    case browserBack = "◀️ Indietro browser (⌘[)"
    case browserForward = "▶️ Avanti browser (⌘])"
    case mediaPlayPause = "⏯️ Play/Pausa"
    case mediaNext = "⏭️ Brano successivo"
    case mediaPrev = "⏮️ Brano precedente"
    case volumeUp = "🔊 Alza volume"
    case volumeDown = "🔉 Abbassa volume"
    case mute = "🔇 Muto"
    case minimize = "➖ Minimizza finestra"
    case fullscreen = "⛶ Schermo intero"
    case closeWindow = "❌ Chiudi finestra (⌘W)"
    case quitApp = "🚪 Esci dall'app (⌘Q)"
    case hideApp = "🙈 Nascondi app (⌘H)"
    case switchApp = "🔀 App successiva (⌘Tab)"
    case missionControl = "🛰️ Mission Control"
    case appExpose = "🗂️ App Exposé"
    case showDesktop = "🖥️ Mostra desktop"
    case launchpad = "🚀 Launchpad"
    case spotlight = "🔍 Spotlight (⌘Spazio)"
    case lockScreen = "🔒 Blocca schermo"
    case screensaver = "✨ Salvaschermo"
    case sleep = "💤 Stop"
    case logout = "👋 Logout"
    case screenshot = "📸 Screenshot su Desktop"
    case emptyTrash = "🗑️ Svuota cestino"
    case doNotDisturb = "🌙 Non disturbare on/off"

    /// true se l'azione richiede un parametro digitato dall'utente
    var needsValue: Bool {
        switch self {
        case .shortcut, .typeText, .openURL, .openApp, .openFile,
             .shell, .appleScript, .notification, .say, .shellValue:
            return true
        default:
            return false
        }
    }
}

struct GestureAction: Codable, Equatable {
    var type: GestureActionType
    var value: String

    static let fermo = GestureAction(type: .none, value: "")

    var summary: String {
        if type.needsValue {
            return "\(type.rawValue) \(value.isEmpty ? "—" : value)".trimmingCharacters(in: .whitespaces)
        }
        return type.rawValue
    }
}

// MARK: - Trigger definiti dall'utente (niente più lista predefinita)

/// Un trigger = un gesto scelto dall'utente + le sue azioni + le impostazioni.
/// Stile BTT: azione discreta, azione al rilascio, e per i fluidi
/// begin / while-moving / end più soglie e asse di movimento.
struct GestureTrigger: Codable, Equatable, Identifiable {
    var id: String
    var gestureId: String
    var customName: String      // "" = usa il nome del gesto
    var action: GestureAction
    var releaseAction: GestureAction?
    var beginAction: GestureAction?
    var continuousAction: GestureAction?
    var endAction: GestureAction?
    var enabled: Bool
    var axis: String            // "auto", "vertical", "horizontal" (solo swipe continui)
    var beginAmount: Double     // movimento per far partire il gesto (unità raw)
    var fullRange: Double       // movimento per 0→100 (unità raw)
    var maxRate: Double         // aggiornamenti/sec max per le azioni continue
    var invertDirection: Bool

    func displayName() -> String {
        if !customName.isEmpty { return customName }
        return TrackpadGesture.byId(gestureId)?.name ?? gestureId
    }

    var isContinuous: Bool {
        TrackpadGesture.byId(gestureId)?.kind == .fluid
    }

    /// Default sensati quando l'utente aggiunge il gesto dal menu ＋
    static func make(gestureId: String) -> GestureTrigger {
        let g = TrackpadGesture.byId(gestureId)
        let cont = g?.kind == .fluid
        var t = GestureTrigger(
            id: UUID().uuidString,
            gestureId: gestureId,
            customName: "",
            action: cont
                ? .init(type: .none, value: "")
                : .init(type: .notification, value: "Gesto: \(g?.name ?? gestureId)"),
            releaseAction: nil,
            beginAction: nil,
            continuousAction: cont ? .init(type: .volumeFollow, value: "") : nil,
            endAction: nil,
            enabled: true,
            axis: "auto",
            beginAmount: 25,
            fullRange: 300,
            maxRate: 60,
            invertDirection: false
        )
        if gestureId == "pinch_cont" { t.beginAmount = 0.02; t.fullRange = 0.5 }
        if gestureId == "rotate_cont" { t.beginAmount = 3; t.fullRange = 90 }
        return t
    }
}
