import AppKit

/// Design system dell'app in stile Apple: colori semantici di sistema (seguono
/// Chiaro/Scuro e l'accento scelto in Impostazioni), tipografia di sistema,
/// controlli nativi. Solo aspetto: nessuna logica dei gesti vive qui.
enum Theme {
    // Sfondi (semantici: si adattano a Chiaro/Scuro)
    static let bg     = NSColor.windowBackgroundColor
    static let panel  = NSColor.controlBackgroundColor
    static let lift   = NSColor.textBackgroundColor
    static let stroke = NSColor.separatorColor

    // Testi
    static let text     = NSColor.labelColor
    static let textSoft = NSColor.secondaryLabelColor
    static let textDim  = NSColor.tertiaryLabelColor

    // Accenti (quello di sistema dell'utente)
    static let accent = NSColor.controlAccentColor
    static let ok     = NSColor.systemGreen
    static let bad    = NSColor.systemRed
    static let warn   = NSColor.systemOrange

    // MARK: - Tipografia

    /// Titolo di sezione: come le intestazioni delle app di sistema.
    static func sectionTitle(_ s: String, color: NSColor = Theme.textSoft, size: CGFloat = 11) -> NSTextField {
        let l = NSTextField(labelWithString: capitalize(s))
        l.font = .systemFont(ofSize: size, weight: .semibold)
        l.textColor = color
        l.maximumNumberOfLines = 1
        l.lineBreakMode = .byTruncatingTail
        return l
    }

    static func body(_ s: String, size: CGFloat = 11.5, color: NSColor = Theme.textSoft) -> NSTextField {
        let l = NSTextField(wrappingLabelWithString: s)
        l.font = .systemFont(ofSize: size)
        l.textColor = color
        l.preferredMaxLayoutWidth = 520
        return l
    }

    private static func capitalize(_ s: String) -> String {
        guard let f = s.first else { return s }
        return String(f).uppercased() + s.dropFirst()
    }

    /// Riga sottile di separazione.
    static func rule() -> NSView {
        let v = ThemeBox(fill: Theme.stroke)
        v.heightAnchor.constraint(equalToConstant: 1).isActive = true
        return v
    }

    // MARK: - Controlli

    static func button(_ title: String, target: AnyObject?, action: Selector?, kind: ButtonKind = .ghost) -> PillButton {
        let b = PillButton(title: title, kind: kind)
        b.target = target
        if let action { b.action = action }
        return b
    }
}

enum ButtonKind { case primary, ghost, danger }

// MARK: - Riquadro tinto

/// View con sfondo e bordo nei colori di sistema. I colori vengono risolti
/// nell'aspetto della view e rifatti quando si passa da Chiaro a Scuro.
final class ThemeBox: NSView {
    var fill: NSColor = .clear { didSet { paint() } }
    var border: NSColor = .clear { didSet { paint() } }
    var radius: CGFloat = 0 { didSet { paint() } }

    init(fill: NSColor = .clear, border: NSColor = .clear, radius: CGFloat = 0) {
        self.fill = fill
        self.border = border
        self.radius = radius
        super.init(frame: .zero)
        wantsLayer = true
        paint()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non usato") }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        paint()
    }

    private func paint() {
        guard let l = layer else { return }
        effectiveAppearance.performAsCurrentDrawingAppearance {
            l.backgroundColor = fill.cgColor
            l.borderColor = border.cgColor
        }
        l.cornerRadius = radius
        l.borderWidth = 1
    }
}

// MARK: - Bottone

/// Bottone in stile macOS: rettangolo arrotondato, primario nel colore
/// d'accento, secondario grigio con bordo, pericolo con testo rosso.
final class PillButton: NSButton {
    private let label: String
    private let kind: ButtonKind

    init(title: String, kind: ButtonKind) {
        self.label = title
        self.kind = kind
        super.init(frame: .zero)
        isBordered = false
        setButtonType(.momentaryChange)
        wantsLayer = true
        layer?.cornerRadius = 6
        focusRingType = .none
        alignment = .center
        applyColors()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non usato") }

    override var intrinsicContentSize: NSSize {
        let s = super.intrinsicContentSize
        return NSSize(width: s.width + 22, height: 28)
    }

    override func mouseDown(with event: NSEvent) {
        layer?.opacity = 0.82
        super.mouseDown(with: event)
        layer?.opacity = 1
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColors()
    }

    private func applyColors() {
        let fg: NSColor
        switch kind {
        case .primary:
            layer?.backgroundColor = Theme.accent.cgColor
            layer?.borderColor = NSColor.clear.cgColor
            fg = .white
        case .ghost:
            layer?.backgroundColor = Theme.panel.cgColor
            layer?.borderColor = Theme.stroke.cgColor
            fg = Theme.text
        case .danger:
            layer?.backgroundColor = Theme.panel.cgColor
            layer?.borderColor = Theme.bad.withAlphaComponent(0.40).cgColor
            fg = Theme.bad
        }
        layer?.borderWidth = 1
        attributedTitle = NSAttributedString(string: label, attributes: [
            .font: NSFont.systemFont(ofSize: 13),
            .foregroundColor: fg,
        ])
    }
}

// MARK: - Card

/// Gruppo in stile Impostazioni di Sistema: titolo sopra il contenuto e
/// riquadro chiaro con angoli arrotondati.
final class CardStack: NSStackView {
    private let padding: CGFloat = 16
    private var widthsLocked = false

    init(title: String) {
        super.init(frame: .zero)
        orientation = .vertical
        alignment = .leading
        spacing = 10
        edgeInsets = NSEdgeInsets(top: padding, left: padding, bottom: padding, right: padding)
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.borderWidth = 1
        paintCard()

        let header = NSStackView(views: [Theme.sectionTitle(title, color: Theme.text, size: 12.5), NSView()])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 8
        header.arrangedSubviews.last?.setContentHuggingPriority(.init(1), for: .horizontal)
        super.addArrangedSubview(header)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non usato") }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        paintCard()
    }

    private func paintCard() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = Theme.panel.cgColor
            layer?.borderColor = Theme.stroke.cgColor
        }
    }

    /// Blocca la larghezza dei contenuti all'interno del pannello.
    func lockWidths() {
        guard !widthsLocked else { return }
        widthsLocked = true
        for v in arrangedSubviews {
            v.translatesAutoresizingMaskIntoConstraints = false
            v.widthAnchor.constraint(equalTo: widthAnchor, constant: -(padding * 2)).isActive = true
        }
    }
}

// MARK: - Tabella

final class GestureRowView: NSTableRowView {
    override var isEmphasized: Bool {
        get { false }
        set {}
    }

    override func drawBackground(in dirtyRect: NSRect) {}

    override func drawSelection(in dirtyRect: NSRect) {
        let r = NSRect(x: 4, y: 3, width: bounds.width - 8, height: bounds.height - 6)
        let p = NSBezierPath(roundedRect: r, xRadius: 7, yRadius: 7)
        Theme.accent.withAlphaComponent(0.16).setFill()
        p.fill()
    }
}

/// Cella della lista: nome del gesto e azione in secondo piano.
final class GestureCellView: NSView {
    private let titleLabel = NSTextField(labelWithString: "")
    private let detailLabel = NSTextField(labelWithString: "")

    init() {
        super.init(frame: .zero)

        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.maximumNumberOfLines = 1
        detailLabel.font = .systemFont(ofSize: 11)
        detailLabel.lineBreakMode = .byTruncatingTail
        detailLabel.maximumNumberOfLines = 1

        let col = NSStackView(views: [titleLabel, detailLabel])
        col.orientation = .vertical
        col.alignment = .leading
        col.spacing = 2
        col.translatesAutoresizingMaskIntoConstraints = false
        addSubview(col)
        NSLayoutConstraint.activate([
            col.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            col.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -6),
            col.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non usato") }

    func configure(title: String, detail: String, enabled: Bool) {
        titleLabel.stringValue = title
        detailLabel.stringValue = detail
        titleLabel.textColor = enabled ? Theme.text : Theme.textDim
        detailLabel.textColor = Theme.textSoft
    }
}
