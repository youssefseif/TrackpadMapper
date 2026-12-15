import AppKit
import ApplicationServices

/// Finestra principale v2: NESSUNA lista predefinita.
/// A sinistra i trigger aggiunti dall'utente con ＋, a destra editor + live detection.
final class MainWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate {
    let store = GestureStore()
    var selection: String = ""

    private var table = NSTableView()
    private var listTitle = NSTextField(labelWithString: "")
    private var statusLabel = NSTextField(labelWithString: "")
    private var statusPill = ThemeBox()
    private var masterSwitch = NSSwitch()
    private var detector = TrackpadView()
    private var fingerLabel = NSTextField(labelWithString: "")
    private var lastLabel = NSTextField(labelWithString: "Fai pinch, ruota, swipe o tocca qui dentro")

    // Editor: azione principale + nome
    private var detailTitle = NSTextField(labelWithString: "")
    private var detailDesc = NSTextField(labelWithString: "")
    private var nameField = NSTextField()
    private var typePopup = NSPopUpButton()
    private var valueField = NSTextField()
    private var activeSwitch = NSSwitch()
    private var hintLabel = NSTextField(labelWithString: "")
    // Rilascio
    private var relRow = NSStackView()
    private var releasePopup = NSPopUpButton()
    private var releaseValueField = NSTextField()
    // Fluido (begin / while / end + tuning)
    private var contSub = NSStackView()
    private var beginPopup = NSPopUpButton()
    private var whilePopup = NSPopUpButton()
    private var whileValueField = NSTextField()
    private var endPopup = NSPopUpButton()
    private var axisPopup = NSPopUpButton()
    private var invertCheck = NSButton()
    private var beginField = NSTextField()
    private var rangeField = NSTextField()
    private var rateField = NSTextField()
    private var keyMonitor: Any?
    private var mtLabel = NSTextField(labelWithString: "")
    private var permLabel = NSTextField(labelWithString: "")
    private var conflictLabel = NSTextField(labelWithString: "")
    private var logView = NSTextView()

    private var editorInputs: [NSView] { [nameField, typePopup, valueField, activeSwitch, releasePopup, releaseValueField, beginPopup, whilePopup, whileValueField, endPopup, axisPopup, invertCheck, beginField, rangeField, rateField] }

    convenience init() {
        let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1180, height: 800),
                           styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
                           backing: .buffered, defer: false)
        win.title = "TrackpadMapper"
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.backgroundColor = Theme.bg
        win.minSize = NSSize(width: 1020, height: 680)
        win.center()
        self.init(window: win)
        win.delegate = self
        buildUI()
        store.onChange = { [weak self] in self?.refresh() }
        if let first = store.triggers.first { selection = first.id }
        refresh()
    }

    // MARK: - Resta accesa

    /// La finestra non si distrugge: si nasconde. Il riconoscitore globale
    /// (e quindi tutti i gesti) continua a girare finché non scegli Esci.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    func showMainWindow() {
        guard let w = window else { return }
        NSApp.activate(ignoringOtherApps: true)
        if w.isMiniaturized { w.deminiaturize(nil) }
        w.makeKeyAndOrderFront(nil)
        w.orderFrontRegardless()
    }

    // MARK: - Costruzione UI

    private func buildUI() {
        guard let content = window?.contentView else { return }

        // Barra superiore dentro la titlebar trasparente
        let mark = NSImageView()
        mark.image = NSImage(systemSymbolName: "hand.draw", accessibilityDescription: nil)
        mark.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        mark.contentTintColor = Theme.accent
        mark.translatesAutoresizingMaskIntoConstraints = false
        mark.widthAnchor.constraint(equalToConstant: 19).isActive = true
        mark.heightAnchor.constraint(equalToConstant: 19).isActive = true
        let wordmark = NSTextField(labelWithString: "TrackpadMapper")
        wordmark.font = .systemFont(ofSize: 14, weight: .semibold)
        wordmark.textColor = Theme.text
        let brand = NSStackView(views: [mark, wordmark])
        brand.orientation = .horizontal
        brand.spacing = 8
        brand.alignment = .centerY

        statusPill.radius = 6
        statusPill.fill = Theme.ok.withAlphaComponent(0.14)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = .systemFont(ofSize: 11.5, weight: .semibold)
        statusLabel.alignment = .center
        statusPill.addSubview(statusLabel)
        NSLayoutConstraint.activate([
            statusLabel.leadingAnchor.constraint(equalTo: statusPill.leadingAnchor, constant: 13),
            statusLabel.trailingAnchor.constraint(equalTo: statusPill.trailingAnchor, constant: -13),
            statusLabel.centerYAnchor.constraint(equalTo: statusPill.centerYAnchor),
            statusPill.heightAnchor.constraint(equalToConstant: 28),
        ])

        masterSwitch.target = self
        masterSwitch.action = #selector(toggleMaster)
        let masterRow = NSStackView(views: [Theme.sectionTitle("mappatura"), masterSwitch])
        masterRow.orientation = .horizontal
        masterRow.spacing = 9
        masterRow.alignment = .centerY

        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let header = NSStackView(views: [brand, spacer, statusPill, masterRow])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 14
        header.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(header)
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 92),
            header.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -22),
            header.topAnchor.constraint(equalTo: content.topAnchor, constant: 26),
            header.heightAnchor.constraint(equalToConstant: 34),
        ])

        let topRule = Theme.rule()
        topRule.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(topRule)
        NSLayoutConstraint.activate([
            topRule.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            topRule.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            topRule.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 12),
        ])

        let split = NSSplitView()
        split.isVertical = true
        split.dividerStyle = .thin
        split.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(split)
        NSLayoutConstraint.activate([
            split.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            split.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            split.topAnchor.constraint(equalTo: topRule.bottomAnchor),
            split.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])

        // Colonna sinistra
        let left = ThemeBox(fill: Theme.bg)
        left.widthAnchor.constraint(greaterThanOrEqualToConstant: 296).isActive = true

        let leftStack = NSStackView()
        leftStack.orientation = .vertical
        leftStack.alignment = .leading
        leftStack.spacing = 12
        leftStack.translatesAutoresizingMaskIntoConstraints = false
        left.addSubview(leftStack)
        NSLayoutConstraint.activate([
            leftStack.leadingAnchor.constraint(equalTo: left.leadingAnchor, constant: 16),
            leftStack.trailingAnchor.constraint(equalTo: left.trailingAnchor, constant: -16),
            leftStack.topAnchor.constraint(equalTo: left.topAnchor, constant: 16),
            leftStack.bottomAnchor.constraint(equalTo: left.bottomAnchor, constant: -16),
        ])

        let listHeader = NSStackView()
        listHeader.orientation = .vertical
        listHeader.alignment = .leading
        listHeader.spacing = 5
        listHeader.addArrangedSubview(Theme.sectionTitle("i tuoi gesti"))
        listTitle.font = .systemFont(ofSize: 15, weight: .semibold)
        listTitle.textColor = Theme.text
        listTitle.maximumNumberOfLines = 2
        listTitle.lineBreakMode = .byWordWrapping
        listHeader.addArrangedSubview(listTitle)
        leftStack.addArrangedSubview(listHeader)

        let addBtn = Theme.button("＋  Nuovo gesto", target: self, action: #selector(showAddMenu(_:)), kind: .primary)
        addBtn.toolTip = "Scegli un gesto e mappalo a un'azione"
        leftStack.addArrangedSubview(addBtn)
        let presetBtn = Theme.button("Preset bordi", target: self, action: #selector(presetEdges))
        presetBtn.toolTip = "Aggiunge i 4 slide sui bordi laterali (8%): destra = brano succ./prec., sinistra = volume"
        leftStack.addArrangedSubview(presetBtn)

        let listWrap = ThemeBox(fill: Theme.lift, border: Theme.stroke, radius: 10)

        table = NSTableView()
        table.backgroundColor = .clear
        table.style = .plain
        table.selectionHighlightStyle = .regular
        table.rowHeight = 54
        table.intercellSpacing = NSSize(width: 0, height: 6)
        table.headerView = nil
        table.focusRingType = .none
        let colOn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("on"))
        colOn.width = 30
        colOn.minWidth = 30
        colOn.maxWidth = 30
        let colName = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("name"))
        colName.width = 220
        colName.resizingMask = .autoresizingMask
        table.addTableColumn(colOn)
        table.addTableColumn(colName)
        table.delegate = self
        table.dataSource = self
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle

        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.documentView = table
        scroll.translatesAutoresizingMaskIntoConstraints = false
        listWrap.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: listWrap.leadingAnchor, constant: 5),
            scroll.trailingAnchor.constraint(equalTo: listWrap.trailingAnchor, constant: -5),
            scroll.topAnchor.constraint(equalTo: listWrap.topAnchor, constant: 6),
            scroll.bottomAnchor.constraint(equalTo: listWrap.bottomAnchor, constant: -6),
        ])
        listWrap.heightAnchor.constraint(greaterThanOrEqualToConstant: 300).isActive = true
        leftStack.addArrangedSubview(listWrap)

        let rowBtns = NSStackView()
        rowBtns.orientation = .horizontal
        rowBtns.spacing = 8
        rowBtns.distribution = .fillEqually
        rowBtns.addArrangedSubview(Theme.button("Ferma tutti", target: self, action: #selector(stopAll)))
        rowBtns.addArrangedSubview(Theme.button("Attiva tutti", target: self, action: #selector(startAll)))
        leftStack.addArrangedSubview(rowBtns)

        let delRow = Theme.button("Elimina selezionato", target: self, action: #selector(deleteOne), kind: .danger)
        delRow.toolTip = "Elimina il gesto selezionato (o premi il tasto Canc)"
        leftStack.addArrangedSubview(delRow)

        for v in leftStack.arrangedSubviews {
            v.translatesAutoresizingMaskIntoConstraints = false
            v.widthAnchor.constraint(equalTo: leftStack.widthAnchor).isActive = true
        }

        // Colonna destra
        let rightScroll = NSScrollView()
        rightScroll.hasVerticalScroller = true
        rightScroll.autohidesScrollers = true
        rightScroll.drawsBackground = false
        rightScroll.borderType = .noBorder
        let right = NSView()
        right.translatesAutoresizingMaskIntoConstraints = false
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        right.addSubview(stack)
        rightScroll.documentView = right
        NSLayoutConstraint.activate([
            right.leadingAnchor.constraint(equalTo: rightScroll.contentView.leadingAnchor),
            right.trailingAnchor.constraint(equalTo: rightScroll.contentView.trailingAnchor),
            right.topAnchor.constraint(equalTo: rightScroll.contentView.topAnchor),
            right.bottomAnchor.constraint(greaterThanOrEqualTo: rightScroll.contentView.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: right.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: right.trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: right.topAnchor, constant: 14),
            stack.bottomAnchor.constraint(equalTo: right.bottomAnchor, constant: -22),
        ])

        // Stato del sistema
        let masterBox = CardStack(title: "Stato del sistema")
        masterBox.addArrangedSubview(Theme.body("L'interruttore in alto spegne o riaccende tutti i gesti. Con la mappatura spenta i gesti si leggono ma non eseguono nulla."))
        mtLabel.font = .systemFont(ofSize: 11.5)
        mtLabel.textColor = Theme.textSoft
        masterBox.addArrangedSubview(mtLabel)
        permLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        masterBox.addArrangedSubview(permLabel)
        let permRow = NSStackView()
        permRow.orientation = .horizontal
        permRow.spacing = 10
        permRow.addArrangedSubview(Theme.button("Apri Accessibilità", target: self, action: #selector(openAX), kind: .primary))
        permRow.addArrangedSubview(Theme.button("Riverifica permessi", target: self, action: #selector(recheckAX)))
        masterBox.addArrangedSubview(permRow)
        masterBox.lockWidths()
        stack.addArrangedSubview(masterBox)

        // Prova i gesti
        let detBox = CardStack(title: "1 · Prova i gesti")
        detBox.addArrangedSubview(Theme.body("Clicca nel riquadro, poi fai il gesto con le dita. Viene riconosciuto, scritto nel log ed esegue le azioni dei TUOI trigger corrispondenti. I gesti che non hai aggiunto non fanno nulla."))
        detector.store = store
        detector.wantsLayer = true
        detector.applyTheme()
        detector.heightAnchor.constraint(equalToConstant: 132).isActive = true
        detector.allowedTouchTypes = [.direct, .indirect]
        detector.wantsRestingTouches = true
        detector.onFire = { [weak self] _ in self?.refresh() }
        detector.onTouchCount = { [weak self] n in
            DispatchQueue.main.async { self?.fingerLabel.stringValue = n > 0 ? "Dita appoggiate: \(n)" : "Appoggia le dita qui (clicca prima nel riquadro)" }
        }
        MTGlobalRecognizer.shared.onTouches = { [weak self] pts in
            self?.detector.setLiveTouches(pts.map { (CGFloat($0.1), CGFloat($0.2)) })
        }
        detBox.addArrangedSubview(detector)
        fingerLabel.font = .systemFont(ofSize: 11)
        fingerLabel.textColor = Theme.textDim
        fingerLabel.stringValue = "Appoggia le dita qui (clicca prima nel riquadro)"
        detBox.addArrangedSubview(fingerLabel)
        lastLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        detBox.addArrangedSubview(lastLabel)
        detBox.addArrangedSubview(Theme.rule())
        detBox.addArrangedSubview(Theme.sectionTitle("simula un gesto di sistema"))
        detBox.addArrangedSubview(Theme.body("Gesti che macOS intercetta prima dell'app (Mission Control ecc.): qui li simuli per testare le tue azioni; per usarli davvero disattivali in Impostazioni di Sistema → Trackpad."))
        let simRow = NSStackView()
        simRow.orientation = .horizontal
        simRow.spacing = 6
        for id in ["edge_swipe_up_right","edge_swipe_down_right","edge_swipe_up_left","edge_swipe_down_left","pinch_in_3f","pinch_out_3f","pinch_in_4f","pinch_out_4f","pinch_in_5f","pinch_out_5f","swipe_left_3f","swipe_right_3f","swipe_up_3f","swipe_down_3f","swipe_left_4f","swipe_right_4f","swipe_up_4f","swipe_down_4f","swipe_up_5f","swipe_down_5f","tap_3f","tap_4f","tap_5f","click_3f","tiptap_left_2f","tiptap_right_2f","smart_zoom","force_touch"] {
            let name = TrackpadGesture.byId(id)?.name ?? id
            let b = Theme.button(name, target: self, action: #selector(simulate(_:)), kind: .ghost)
            b.identifier = NSUserInterfaceItemIdentifier(id)
            b.attributedTitle = NSAttributedString(string: name, attributes: [
                .font: NSFont.systemFont(ofSize: 10.5, weight: .medium),
                .foregroundColor: Theme.textSoft,
            ])
            simRow.addArrangedSubview(b)
        }
        let simScroll = NSScrollView()
        simScroll.hasHorizontalScroller = true
        simScroll.drawsBackground = false
        simScroll.borderType = .noBorder
        simScroll.documentView = simRow
        simRow.translatesAutoresizingMaskIntoConstraints = false
        simScroll.heightAnchor.constraint(equalToConstant: 40).isActive = true
        NSLayoutConstraint.activate([
            simRow.leadingAnchor.constraint(equalTo: simScroll.contentView.leadingAnchor),
            simRow.topAnchor.constraint(equalTo: simScroll.contentView.topAnchor),
            simRow.bottomAnchor.constraint(equalTo: simScroll.contentView.bottomAnchor),
        ])
        detBox.addArrangedSubview(simScroll)
        detBox.lockWidths()
        stack.addArrangedSubview(detBox)

        // Editor
        let edBox = CardStack(title: "2 · Riprogramma il gesto")
        detailTitle.font = .systemFont(ofSize: 15, weight: .semibold)
        detailTitle.textColor = Theme.text
        detailDesc.font = .systemFont(ofSize: 11.5)
        detailDesc.textColor = Theme.textSoft
        edBox.addArrangedSubview(detailTitle)
        edBox.addArrangedSubview(detailDesc)

        nameField.placeholderString = "nome personalizzato (facoltativo)"
        nameField.font = .systemFont(ofSize: 12.5)
        nameField.focusRingType = .none
        nameField.target = self
        nameField.action = #selector(nameChanged)
        activeSwitch.target = self
        activeSwitch.action = #selector(activeToggled)
        let nameRow = NSStackView(views: [Theme.sectionTitle("nome"), nameField, Theme.sectionTitle("attivo"), activeSwitch])
        nameRow.orientation = .horizontal
        nameRow.spacing = 10
        nameRow.alignment = .centerY
        nameRow.setCustomSpacing(18, after: nameField)
        edBox.addArrangedSubview(nameRow)

        edBox.addArrangedSubview(Theme.sectionTitle("azione quando scatta", color: Theme.textSoft))
        typePopup.removeAllItems()
        typePopup.addItems(withTitles: GestureActionType.allCases.map { $0.rawValue })
        typePopup.font = .systemFont(ofSize: 12)
        typePopup.focusRingType = .none
        typePopup.target = self
        typePopup.action = #selector(typeChanged)
        edBox.addArrangedSubview(typePopup)
        valueField.placeholderString = "valore azione…"
        valueField.font = .systemFont(ofSize: 12.5)
        valueField.focusRingType = .none
        valueField.target = self
        valueField.action = #selector(valueChanged)
        edBox.addArrangedSubview(valueField)
        hintLabel.font = .systemFont(ofSize: 11)
        hintLabel.textColor = Theme.textDim
        edBox.addArrangedSubview(hintLabel)

        relRow.orientation = .horizontal
        relRow.spacing = 10
        relRow.alignment = .centerY
        releasePopup.removeAllItems()
        releasePopup.addItem(withTitle: "(nessuna)")
        releasePopup.addItems(withTitles: GestureActionType.allCases.map { $0.rawValue })
        releasePopup.font = .systemFont(ofSize: 12)
        releasePopup.focusRingType = .none
        releasePopup.target = self
        releasePopup.action = #selector(releaseChanged)
        releaseValueField.placeholderString = "valore (se richiesto)"
        releaseValueField.font = .systemFont(ofSize: 12.5)
        releaseValueField.focusRingType = .none
        releaseValueField.target = self
        releaseValueField.action = #selector(releaseValueChanged)
        relRow.addArrangedSubview(Theme.sectionTitle("al rilascio ultimo dito", color: Theme.textSoft))
        relRow.addArrangedSubview(releasePopup)
        relRow.addArrangedSubview(releaseValueField)
        edBox.addArrangedSubview(relRow)

        contSub.orientation = .vertical
        contSub.alignment = .leading
        contSub.spacing = 9
        contSub.addArrangedSubview(Theme.rule())
        contSub.addArrangedSubview(Theme.sectionTitle("gesto fluido · azioni e sensibilità", color: Theme.textSoft))

        func row(_ views: [NSView]) -> NSStackView {
            let r = NSStackView(views: views)
            r.orientation = .horizontal
            r.spacing = 8
            r.alignment = .centerY
            return r
        }
        beginPopup.removeAllItems()
        beginPopup.addItem(withTitle: "(nessuna)")
        beginPopup.addItems(withTitles: GestureActionType.allCases.map { $0.rawValue })
        beginPopup.font = .systemFont(ofSize: 12)
        beginPopup.focusRingType = .none
        beginPopup.target = self
        beginPopup.action = #selector(beginChanged)
        contSub.addArrangedSubview(row([Theme.sectionTitle("all'inizio"), beginPopup]))

        whilePopup.removeAllItems()
        whilePopup.addItems(withTitles: GestureActionType.allCases.map { $0.rawValue })
        whilePopup.font = .systemFont(ofSize: 12)
        whilePopup.focusRingType = .none
        whilePopup.target = self
        whilePopup.action = #selector(whileChanged)
        whileValueField.placeholderString = "comando ($TRIGGER_VALUE disponibile)"
        whileValueField.font = .systemFont(ofSize: 12.5)
        whileValueField.focusRingType = .none
        whileValueField.target = self
        whileValueField.action = #selector(whileValueChanged)
        contSub.addArrangedSubview(row([Theme.sectionTitle("mentre si muove"), whilePopup, whileValueField]))

        endPopup.removeAllItems()
        endPopup.addItem(withTitle: "(nessuna)")
        endPopup.addItems(withTitles: GestureActionType.allCases.map { $0.rawValue })
        endPopup.font = .systemFont(ofSize: 12)
        endPopup.focusRingType = .none
        endPopup.target = self
        endPopup.action = #selector(endChanged)
        contSub.addArrangedSubview(row([Theme.sectionTitle("alla fine"), endPopup]))

        axisPopup.removeAllItems()
        axisPopup.addItems(withTitles: ["auto", "vertical", "horizontal"])
        axisPopup.font = .systemFont(ofSize: 12)
        axisPopup.focusRingType = .none
        axisPopup.target = self
        axisPopup.action = #selector(axisChanged)
        invertCheck = NSButton(checkboxWithTitle: "Inverti direzione", target: self, action: #selector(invertChanged))
        invertCheck.font = .systemFont(ofSize: 11.5)
        contSub.addArrangedSubview(row([Theme.sectionTitle("asse"), axisPopup, invertCheck]))

        for f in [beginField, rangeField, rateField] {
            f.font = .monospacedSystemFont(ofSize: 11.5, weight: .regular)
            f.focusRingType = .none
            f.target = self
            f.action = #selector(tuningChanged)
            f.widthAnchor.constraint(equalToConstant: 64).isActive = true
        }
        contSub.addArrangedSubview(row([Theme.sectionTitle("inizio dopo"), beginField,
                                        Theme.sectionTitle("0→100 ogni"), rangeField,
                                        Theme.sectionTitle("max/sec"), rateField]))
        contSub.addArrangedSubview(Theme.body("Swipe/edge: pixel · Pinch: magnificazione (0.02/0.5) · Rotazione: gradi (3/90). «0→100 ogni» = movimento per tutto il range volume/luminosità.", color: Theme.textDim))
        edBox.addArrangedSubview(contSub)

        let edBtns = NSStackView()
        edBtns.orientation = .horizontal
        edBtns.spacing = 8
        edBtns.addArrangedSubview(Theme.button("▶  Prova azione", target: self, action: #selector(tryAction), kind: .primary))
        edBtns.addArrangedSubview(Theme.button("Prova while", target: self, action: #selector(tryWhile)))
        edBtns.addArrangedSubview(Theme.button("Prova rilascio", target: self, action: #selector(tryRelease)))
        edBtns.addArrangedSubview(Theme.button("Ferma", target: self, action: #selector(stopOne)))
        edBtns.addArrangedSubview(Theme.button("Elimina gesto", target: self, action: #selector(deleteOne), kind: .danger))
        edBtns.addArrangedSubview(Theme.button("Esporta JSON", target: self, action: #selector(exportJSON)))
        edBox.addArrangedSubview(edBtns)
        edBox.lockWidths()
        stack.addArrangedSubview(edBox)

        // Log
        let logBox = CardStack(title: "3 · Gesti rilevati")
        let logScroll = NSScrollView()
        logScroll.hasVerticalScroller = true
        logScroll.autohidesScrollers = true
        logScroll.drawsBackground = true
        logScroll.backgroundColor = Theme.lift
        logScroll.borderType = .noBorder
        logScroll.wantsLayer = true
        logScroll.layer?.cornerRadius = 8
        logScroll.layer?.masksToBounds = true
        logScroll.heightAnchor.constraint(equalToConstant: 190).isActive = true
        logView.isEditable = false
        logView.drawsBackground = false
        logView.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        logView.textColor = Theme.textSoft
        logView.textContainerInset = NSSize(width: 12, height: 10)
        logView.frame = NSRect(x: 0, y: 0, width: 620, height: 190)
        logView.autoresizingMask = [.width]
        logView.textContainer?.widthTracksTextView = true
        logScroll.documentView = logView
        logBox.addArrangedSubview(logScroll)
        logBox.addArrangedSubview(Theme.button("Pulisci log", target: self, action: #selector(clearLog)))
        logBox.lockWidths()
        stack.addArrangedSubview(logBox)

        // Gesti di sistema e conflitti
        let sysBox = CardStack(title: "Gesti di sistema")
        let sysText = NSTextField(wrappingLabelWithString: "I gesti riservati da macOS (Mission Control, cambio desktop, swipe 3 dita del browser…) vanno spenti anche in Impostazioni di Sistema → Trackpad, altrimenti il sistema li consuma prima dell'app.")
        sysText.font = .systemFont(ofSize: 11.5)
        sysText.textColor = Theme.textSoft
        sysText.preferredMaxLayoutWidth = 520
        sysBox.addArrangedSubview(sysText)
        let sysBtns = NSStackView()
        sysBtns.orientation = .horizontal
        sysBtns.spacing = 8
        sysBtns.addArrangedSubview(Theme.button("Apri Trackpad di sistema", target: self, action: #selector(openTrackpad)))
        sysBtns.addArrangedSubview(Theme.button("Apri Mission Control", target: self, action: #selector(openExpose)))
        sysBox.addArrangedSubview(sysBtns)

        sysBox.addArrangedSubview(Theme.rule())
        sysBox.addArrangedSubview(Theme.sectionTitle("conflitti rilevati", color: Theme.warn))
        conflictLabel.font = .systemFont(ofSize: 11.5)
        conflictLabel.textColor = Theme.textSoft
        conflictLabel.preferredMaxLayoutWidth = 520
        sysBox.addArrangedSubview(conflictLabel)
        let confBtns = NSStackView()
        confBtns.orientation = .horizontal
        confBtns.spacing = 8
        confBtns.addArrangedSubview(Theme.button("Disattiva quelli in conflitto", target: self, action: #selector(disableConflicts)))
        confBtns.addArrangedSubview(Theme.button("Ripristina gesti sistema", target: self, action: #selector(restoreConflicts)))
        sysBox.addArrangedSubview(confBtns)
        sysBox.lockWidths()
        stack.addArrangedSubview(sysBox)

        let spacerBottom = NSView()
        spacerBottom.heightAnchor.constraint(equalToConstant: 8).isActive = true
        stack.addArrangedSubview(spacerBottom)

        for v in stack.arrangedSubviews {
            v.translatesAutoresizingMaskIntoConstraints = false
            v.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }

        // Live-editing: aggiorna mentre scrivi, senza Invio
        for f in [nameField, valueField, releaseValueField, whileValueField, beginField, rangeField, rateField] {
            NotificationCenter.default.addObserver(self, selector: #selector(liveEdit(_:)), name: NSControl.textDidChangeNotification, object: f)
        }

        split.addArrangedSubview(left)
        split.addArrangedSubview(rightScroll)
        split.setPosition(320, ofDividerAt: 0)

        // Tasto Canc/Backspace elimina il trigger selezionato (solo se non stai scrivendo)
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self, e.keyCode == 51 || e.keyCode == 117 else { return e }
            guard let win = self.window, e.window == win else { return e }
            if win.firstResponder is NSText { return e }
            guard self.table.selectedRow >= 0 else { return e }
            self.deleteOne()
            return nil
        }
    }


    // MARK: - Menu ＋ Aggiungi gesto

    @objc func showAddMenu(_ sender: NSButton) {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let symbolCfg = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
        for count in 1...5 {
            let label = count == 1 ? "1 dito" : "\(count) dita"
            let items = TrackpadGesture.catalog.filter { $0.fingers == label }
            guard !items.isEmpty else { continue }
            let head = NSMenuItem(title: label, action: nil, keyEquivalent: "")
            head.attributedTitle = NSAttributedString(string: label.uppercased(), attributes: [
                .font: NSFont.systemFont(ofSize: 11, weight: .semibold),
                .foregroundColor: NSColor.secondaryLabelColor,
                .kern: 0.6,
            ])
            head.image = fingerIcon(count)
            menu.addItem(head)
            for g in items {
                let it = NSMenuItem(title: g.name, action: #selector(addPicked(_:)), keyEquivalent: "")
                it.representedObject = g.id
                it.target = self
                it.image = NSImage(systemSymbolName: g.symbol, accessibilityDescription: nil)?
                    .withSymbolConfiguration(symbolCfg)
                it.toolTip = g.descriptionIT
                menu.addItem(it)
            }
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.maxY + 6), in: sender)
    }

    /// Icona della tendina: un pallino per ogni dito.
    private func fingerIcon(_ count: Int) -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            let n = CGFloat(max(1, min(count, 5)))
            let r: CGFloat = n >= 5 ? 1.9 : 2.3
            let gap: CGFloat = 1.4
            let total = n * 2 * r + (n - 1) * gap
            var x = (rect.width - total) / 2 + r
            NSColor.black.setFill()
            for _ in 0 ..< Int(n) {
                NSBezierPath(ovalIn: NSRect(x: x - r, y: rect.midY - r, width: r * 2, height: r * 2)).fill()
                x += 2 * r + gap
            }
            return true
        }
        img.isTemplate = true
        return img
    }

    /// Preset bordi: destra = brani, sinistra = volume. Non duplica.
    @objc func presetEdges() {
        let r = store.applyEdgePreset()
        store.note(r.added + r.updated > 0
            ? "Preset bordi 🎵: destra = brani, sinistra = volume."
            : "Preset bordi già presente: modifica le azioni nel riquadro 2.")
        if let first = store.triggers.first(where: { $0.gestureId == "edge_swipe_up_right" }) {
            selection = first.id
        }
        refresh()
    }
    @objc func addPicked(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        store.addTrigger(gestureId: id)
        if let last = store.triggers.last { selection = last.id }
        refresh()
        if let i = store.triggers.firstIndex(where: { $0.id == selection }) {
            table.selectRowIndexes(IndexSet(integer: i), byExtendingSelection: false)
            table.scrollRowToVisible(i)
        }
    }

    // MARK: - Refresh

    private var isRefreshing = false
    func refresh() {
        if isRefreshing { return }
        isRefreshing = true
        defer { isRefreshing = false }
        listTitle.stringValue = store.triggers.isEmpty
            ? "Nessun gesto ancora"
            : "\(store.triggers.count) gesti configurati"
        table.reloadData()
        statusLabel.stringValue = store.masterEnabled ? "Mappatura attiva" : "Tutto fermo"
        statusLabel.textColor = store.masterEnabled ? Theme.ok : Theme.bad
        statusPill.fill = (store.masterEnabled ? Theme.ok : Theme.bad).withAlphaComponent(0.14)
        masterSwitch.state = store.masterEnabled ? .on : .off
        mtLabel.stringValue = MTGlobalRecognizer.isRunning
            ? "Multitouch globale: ATTIVO ✅ (conte dita vere, funziona in background)"
            : "Multitouch globale: non attivo — rilevamento standard (solo a finestra attiva)"
        let axOK = AXIsProcessTrusted()
        permLabel.stringValue = axOK
            ? "Accessibilità: OK ✅ (tasti, click e brani funzionano)"
            : "Accessibilità: MANCANTE ⛔ — i gesti si leggono ma le azioni NON partono"
        permLabel.textColor = axOK ? Theme.ok : Theme.bad
        refreshConflicts()
        if let id = store.lastDetectedId, let g = TrackpadGesture.byId(id) {
            lastLabel.stringValue = "Ultimo rilevato: \(g.name)"
            lastLabel.textColor = Theme.accent
        } else {
            lastLabel.stringValue = "Fai pinch, ruota, swipe o tocca qui dentro"
            lastLabel.textColor = Theme.textDim
        }
        guard let t = store.trigger(id: selection) else {
            detailTitle.stringValue = store.triggers.isEmpty ? "Aggiungi il tuo primo gesto con ＋" : "Seleziona un gesto a sinistra"
            detailDesc.stringValue = "Solo i gesti che aggiungi eseguono azioni. Quelli di sistema non in lista non fanno nulla qui."
            setEditorEnabled(false)
            logView.string = store.log.joined(separator: "\n")
            return
        }
        setEditorEnabled(true)
        let g = TrackpadGesture.byId(t.gestureId)
        detailTitle.stringValue = "\(t.displayName()) — \(g?.fingers ?? "")"
        detailDesc.stringValue = g?.descriptionIT ?? ""
        setText(nameField, t.customName)
        typePopup.selectItem(withTitle: t.action.type.rawValue)
        setText(valueField, t.action.value)
        valueField.placeholderString = placeholder(for: t.action.type)
        valueField.isEditable = t.action.type.needsValue
        valueField.alphaValue = t.action.type.needsValue ? 1.0 : 0.45
        activeSwitch.state = t.enabled ? .on : .off
        hintLabel.stringValue = hint(for: t.action.type)
        // Rilascio (solo discreti)
        relRow.isHidden = t.isContinuous
        if let rel = t.releaseAction {
            releasePopup.selectItem(withTitle: rel.type.rawValue)
            setText(releaseValueField, rel.value)
        } else {
            releasePopup.selectItem(withTitle: "(nessuna)")
            setText(releaseValueField, "")
        }
        releaseValueField.isEditable = (t.releaseAction?.type.needsValue) ?? false
        releaseValueField.alphaValue = releaseValueField.isEditable ? 1.0 : 0.45
        // Fluido
        contSub.isHidden = !t.isContinuous
        if let b = t.beginAction { beginPopup.selectItem(withTitle: b.type.rawValue) }
        else { beginPopup.selectItem(withTitle: "(nessuna)") }
        if let w = t.continuousAction { whilePopup.selectItem(withTitle: w.type.rawValue) }
        setText(whileValueField, t.continuousAction?.value ?? "")
        whileValueField.isEditable = (t.continuousAction?.type.needsValue) ?? false
        whileValueField.alphaValue = whileValueField.isEditable ? 1.0 : 0.45
        if let e = t.endAction { endPopup.selectItem(withTitle: e.type.rawValue) }
        else { endPopup.selectItem(withTitle: "(nessuna)") }
        axisPopup.selectItem(withTitle: t.axis)
        axisPopup.isEnabled = t.gestureId.hasPrefix("swipe_cont")
        invertCheck.state = t.invertDirection ? .on : .off
        setText(beginField, num(t.beginAmount))
        setText(rangeField, num(t.fullRange))
        setText(rateField, num(t.maxRate))
        logView.string = store.log.joined(separator: "\n")
    }

    private func setEditorEnabled(_ on: Bool) {
        for v in editorInputs { (v as? NSControl)?.isEnabled = on }
    }

    private func setText(_ f: NSTextField, _ s: String) {
        if f.stringValue != s && window?.firstResponder != f.currentEditor() {
            f.stringValue = s
        }
    }

    private func num(_ d: Double) -> String {
        d.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(d)) : String(d)
    }

    private func numField(_ f: NSTextField, fallback: Double) -> Double {
        Double(f.stringValue.replacingOccurrences(of: ",", with: ".")) ?? fallback
    }

    private func placeholder(for t: GestureActionType) -> String {
        switch t {
        case .none: return "Nessun valore (gesto fermo)"
        case .shortcut: return "es. cmd+c, cmd+shift+t, alt+left, cmd+-, ctrl+up"
        case .typeText: return "Testo da digitare ovunque (es. la tua email)"
        case .openURL: return "es. google.com, https://apple.com"
        case .openApp: return "es. Notes, Safari, Spotify"
        case .openFile: return "es. ~/Desktop, /Applications"
        case .shell: return "es. say ciao && open -a Safari"
        case .shellValue: return "comando; usa $TRIGGER_VALUE (0…100) e $TRIGGER_DELTA"
        case .appleScript: return "es. tell application \"Music\" to playpause"
        case .notification: return "Testo della notifica"
        case .say: return "Testo da leggere ad alta voce"
        case .volumeFollow: return "Nessun parametro: imposta «Mentre si muove» su Volume"
        case .brightnessFollow: return "Nessun parametro: imposta «Mentre si muove» su Luminosità"
        default: return "Nessun parametro: azione immediata, premi Prova!"
        }
    }

    private func hint(for t: GestureActionType) -> String {
        switch t {
        case .shortcut: return "Suggerimento: pinch → cmd++ / cmd+- (zoom), swipe 3 dita → cmd+[ e cmd+] (avanti/indietro)."
        case .typeText: return "Digita il testo nell'app attiva (incolla via appunti + ⌘V)."
        case .shellValue: return "Eseguito a ogni aggiornamento (max/sec): $TRIGGER_VALUE è 0…100, $TRIGGER_DELTA lo spostamento."
        case .volumeFollow, .brightnessFollow: return "Questi binding funzionano solo in «Mentre si muove» dei gesti fluidi, non come azione singola."
        case .none: return "Fermo = rilevato nel log ma non esegue nulla."
        default: return "Seleziona e premi ▶️ Prova azione per testarla subito."
        }
    }

    // MARK: - Table (i tuoi trigger)

    func numberOfRows(in tableView: NSTableView) -> Int { store.triggers.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard row < store.triggers.count else { return nil }
        let t = store.triggers[row]
        if tableColumn?.identifier.rawValue == "on" {
            let cb = NSButton(checkboxWithTitle: "", target: self, action: #selector(rowToggled(_:)))
            cb.identifier = NSUserInterfaceItemIdentifier(t.id)
            cb.state = t.enabled ? .on : .off
            cb.controlSize = .small
            cb.focusRingType = .none
            return centered(cb)
        }
        var second = t.action.summary
        if let w = t.continuousAction, t.isContinuous { second += " · 🌊 \(w.summary)" }
        else if let r = t.releaseAction { second += " · \(r.summary)" }
        let cell = GestureCellView()
        cell.configure(title: t.displayName(), detail: second, enabled: store.masterEnabled && t.enabled)
        return cell
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        GestureRowView()
    }

    private func centered(_ v: NSView) -> NSView {
        let holder = NSView()
        v.translatesAutoresizingMaskIntoConstraints = false
        holder.addSubview(v)
        NSLayoutConstraint.activate([
            v.centerXAnchor.constraint(equalTo: holder.centerXAnchor),
            v.centerYAnchor.constraint(equalTo: holder.centerYAnchor),
        ])
        return holder
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        let r = table.selectedRow
        guard r >= 0 && r < store.triggers.count else { return }
        selection = store.triggers[r].id
        refresh()
    }

    // MARK: - Mutazioni trigger

    private func mutateSelected(_ f: (inout GestureTrigger) -> Void) {
        guard var t = store.trigger(id: selection) else { return }
        f(&t)
        store.update(t)
    }

    @objc func rowToggled(_ sender: NSButton) {
        let id = sender.identifier?.rawValue ?? ""
        guard var t = store.trigger(id: id) else { return }
        t.enabled = (sender.state == .on)
        store.update(t)
    }

    @objc func stopAll() { store.fermiTutti() }
    @objc func startAll() { store.attivaTutti() }
    @objc func toggleMaster() { store.masterEnabled = (masterSwitch.state == .on) }
    @objc func activeToggled() { mutateSelected { $0.enabled = (self.activeSwitch.state == .on) } }

    @objc func nameChanged() { mutateSelected { $0.customName = self.nameField.stringValue } }
    @objc func typeChanged() {
        let title = typePopup.titleOfSelectedItem ?? GestureActionType.none.rawValue
        let ty = GestureActionType(rawValue: title) ?? .none
        mutateSelected {
            let old = $0.action.value
            $0.action = .init(type: ty, value: old)
        }
    }
    @objc func valueChanged() {
        mutateSelected {
            let ty = $0.action.type
            $0.action = .init(type: ty, value: self.valueField.stringValue)
        }
    }
    @objc func releaseChanged() {
        let title = releasePopup.titleOfSelectedItem ?? "(nessuna)"
        if title == "(nessuna)" { mutateSelected { $0.releaseAction = nil } ; return }
        let ty = GestureActionType(rawValue: title) ?? .none
        mutateSelected { $0.releaseAction = .init(type: ty, value: $0.releaseAction?.value ?? "") }
    }
    @objc func releaseValueChanged() {
        mutateSelected {
            if let r = $0.releaseAction {
                $0.releaseAction = .init(type: r.type, value: self.releaseValueField.stringValue)
            }
        }
    }
    @objc func beginChanged() {
        setAuxPopup(beginPopup, keyPath: \.beginAction)
    }
    @objc func endChanged() {
        setAuxPopup(endPopup, keyPath: \.endAction)
    }
    @objc func whileChanged() {
        let title = whilePopup.titleOfSelectedItem ?? GestureActionType.none.rawValue
        let ty = GestureActionType(rawValue: title) ?? .none
        mutateSelected {
            let old = $0.continuousAction?.value ?? ""
            $0.continuousAction = .init(type: ty, value: old)
        }
    }
    @objc func whileValueChanged() {
        mutateSelected {
            if let w = $0.continuousAction {
                $0.continuousAction = .init(type: w.type, value: self.whileValueField.stringValue)
            }
        }
    }
    private func setAuxPopup(_ popup: NSPopUpButton, keyPath: WritableKeyPath<GestureTrigger, GestureAction?>) {
        let title = popup.titleOfSelectedItem ?? "(nessuna)"
        if title == "(nessuna)" { mutateSelected { $0[keyPath: keyPath] = nil } ; return }
        let ty = GestureActionType(rawValue: title) ?? .none
        mutateSelected { $0[keyPath: keyPath] = .init(type: ty, value: "") }
    }
    @objc func axisChanged() {
        mutateSelected { $0.axis = self.axisPopup.titleOfSelectedItem ?? "auto" }
    }
    @objc func invertChanged() {
        mutateSelected { $0.invertDirection = (self.invertCheck.state == .on) }
    }
    @objc func tuningChanged() { commitTuning() }
    private func commitTuning() {
        mutateSelected {
            $0.beginAmount = self.numField(self.beginField, fallback: $0.beginAmount)
            $0.fullRange = self.numField(self.rangeField, fallback: $0.fullRange)
            $0.maxRate = self.numField(self.rateField, fallback: $0.maxRate)
        }
    }
    @objc func liveEdit(_ note: Notification) {
        guard let f = note.object as? NSTextField, store.trigger(id: selection) != nil else { return }
        if f === valueField { valueChanged() }
        else if f === nameField { nameChanged() }
        else if f === releaseValueField { releaseValueChanged() }
        else if f === whileValueField { whileValueChanged() }
        else if f === beginField || f === rangeField || f === rateField { commitTuning() }
    }

    // MARK: - Prova / ferma / elimina / export

    @objc func tryAction() {
        guard let t = store.trigger(id: selection) else { return }
        valueChanged()
        ActionRunner.run(gestureId: t.gestureId, action: t.action, store: store)
    }
    @objc func tryWhile() {
        guard let t = store.trigger(id: selection), let w = t.continuousAction else {
            store.note("Nessuna azione «Mentre si muove» impostata."); return
        }
        ActionRunner.run(gestureId: t.gestureId, action: w, store: store)
    }
    @objc func tryRelease() {
        guard let t = store.trigger(id: selection), let r = t.releaseAction else {
            store.note("Nessuna azione al rilascio impostata."); return
        }
        ActionRunner.run(gestureId: t.gestureId, action: r, store: store)
    }
    @objc func stopOne() {
        mutateSelected { $0.enabled = false }
    }
    @objc func deleteOne() {
        // Preferisci la riga selezionata in tabella, altrimenti l'editor corrente
        let r = table.selectedRow
        let id: String
        if r >= 0 && r < store.triggers.count { id = store.triggers[r].id }
        else if !selection.isEmpty { id = selection }
        else { store.note("Niente da eliminare: seleziona prima un gesto a sinistra."); return }
        store.deleteTrigger(id: id)
        selection = store.triggers.first?.id ?? ""
        refresh()
        if let i = store.triggers.firstIndex(where: { $0.id == selection }), !selection.isEmpty {
            table.selectRowIndexes(IndexSet(integer: i), byExtendingSelection: false)
        }
    }
    @objc func clearLog() { store.log = []; store.note("Log pulito.") }
    @objc func exportJSON() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(store.exportJSON(), forType: .string)
        store.note("Trigger copiati negli appunti (JSON).")
    }
    @objc func simulate(_ sender: NSButton) {
        let id = sender.identifier?.rawValue ?? ""
        guard !id.isEmpty else { return }
        detector.simulate(id)
    }
    @objc func disableConflicts() {
        let c = NativeGestureConflicts.currentConflicts(triggers: store.triggers)
        NativeGestureConflicts.disable(c.map { $0.native }, store: store)
    }
    @objc func restoreConflicts() {
        NativeGestureConflicts.restore(NativeGestureConflicts.disabledByUs(), store: store)
    }
    private func refreshConflicts() {
        let c = NativeGestureConflicts.currentConflicts(triggers: store.triggers)
        if c.isEmpty {
            conflictLabel.textColor = Theme.textSoft
            let restored = NativeGestureConflicts.disabledByUs()
            conflictLabel.stringValue = restored.isEmpty
                ? "Nessun conflitto: nessun tuo gesto collide coi gesti di sistema attivi."
                : "Nessun conflitto attivo. Puoi ripristinare i gesti di sistema disattivati prima."
        } else {
            conflictLabel.textColor = Theme.warn
            let lines = c.map { "• \($0.native.title)\n    tuoi: \($0.triggers.joined(separator: ", "))" }
            conflictLabel.stringValue = "In conflitto (il sistema li mangia prima dell'app):\n" + lines.joined(separator: "\n")
        }
    }
    @objc func openAX() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") { NSWorkspace.shared.open(url) }
    }
    @objc func recheckAX() {
        if AXIsProcessTrusted() {
            store.note("Accessibilità: OK ✅. Se un'azione non parte, premi ▶️ Prova azione e guarda il log.")
        } else {
            store.note("Accessibilità: ancora mancante. Togli e RIMETTI la spunta a TrackpadMapper (dopo ogni aggiornamento va rifatto), poi riavvia l'app.")
        }
        refresh()
    }
    @objc func openTrackpad() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.trackpad") { NSWorkspace.shared.open(url) }
    }
    @objc func openExpose() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.expose") { NSWorkspace.shared.open(url) }
    }
}
