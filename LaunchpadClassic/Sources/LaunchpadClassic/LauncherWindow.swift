import AppKit
import CoreImage
import QuartzCore

// MARK: - Vecchio Launchpad: overlay fullscreen, griglia, pagine, ricerca,
// drag-to-reorder, cartelle, jiggle con ×, Esc per chiudere.

let SlotDragType = NSPasteboard.PasteboardType("com.launchpadclassic.slot")

// MARK: Finestra (tasti, swipe pagine, Opzione=jiggle, pressione lunga=jiggle)

final class LPWindow: NSWindow {
    weak var overlay: LauncherOverlay?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard let ov = overlay else { super.keyDown(with: event); return }
        if ov.handleKey(event) { return }
        super.keyDown(with: event)
    }

    override func swipe(with event: NSEvent) {
        guard let ov = overlay else { return }
        if event.deltaX < 0 { ov.nextPage() } else if event.deltaX > 0 { ov.prevPage() }
    }

    override func flagsChanged(with event: NSEvent) {
        overlay?.setJiggle(event.modifierFlags.contains(.option), sticky: false)
    }

    override func mouseDown(with event: NSEvent) {
        overlay?.pressBegan(at: event.locationInWindow)
        super.mouseDown(with: event)
    }

    override func mouseMoved(with event: NSEvent) {
        overlay?.hoverUpdate(at: event.locationInWindow)
        super.mouseMoved(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        overlay?.pressEnded()
        super.mouseUp(with: event)
    }
}

// MARK: Cella icona

final class SlotItem: NSCollectionViewItem {
    static let id = NSUserInterfaceItemIdentifier("Slot")
    var viewIndex: Int = 0
    weak var overlay: LauncherOverlay?
    private var iconView = NSImageView()
    private var nameLabel = NSTextField(labelWithString: "")
    private var deleteBtn: NSButton!
    private var ringOn = false

    override func loadView() {
        let v = NSView()
        v.wantsLayer = true
        v.frame = NSRect(x: 0, y: 0, width: 112, height: 134)
        iconView.frame = NSRect(x: 20, y: 46, width: 72, height: 72)
        iconView.imageScaling = .scaleProportionallyUpOrDown
        v.addSubview(iconView)
        nameLabel.frame = NSRect(x: 2, y: 8, width: 108, height: 32)
        nameLabel.isEditable = false
        nameLabel.isBordered = false
        nameLabel.drawsBackground = false
        nameLabel.textColor = .white
        nameLabel.font = .systemFont(ofSize: 12)
        nameLabel.alignment = .center
        nameLabel.maximumNumberOfLines = 2
        nameLabel.lineBreakMode = .byTruncatingTail
        v.addSubview(nameLabel)
        deleteBtn = NSButton(title: "✕", target: self, action: #selector(deleteTapped))
        deleteBtn.font = .boldSystemFont(ofSize: 11)
        deleteBtn.bezelStyle = .regularSquare
        deleteBtn.wantsLayer = true
        deleteBtn.layer?.cornerRadius = 11
        deleteBtn.layer?.backgroundColor = NSColor(white: 0.15, alpha: 0.95).cgColor
        deleteBtn.contentTintColor = .white
        deleteBtn.frame = NSRect(x: 8, y: 104, width: 22, height: 22)
        deleteBtn.isHidden = true
        v.addSubview(deleteBtn)
        self.view = v
    }

    func configure(slot: Slot, index: Int, jiggle: Bool, overlay: LauncherOverlay) {
        self.viewIndex = index
        self.overlay = overlay
        if slot.isFolder {
            iconView.image = LauncherOverlay.folderIcon(children: slot.children ?? [])
            nameLabel.stringValue = slot.name ?? "Cartella"
            deleteBtn.isHidden = true
        } else if let p = slot.path {
            iconView.image = LaunchDB.icon(forApp: p, size: 128)
            nameLabel.stringValue = LaunchDB.displayName(forApp: p)
            deleteBtn.isHidden = !(jiggle && LaunchDB.canDelete(path: p))
        }
        setJiggling(jiggle && !slot.isFolder)
    }

    func setJiggling(_ on: Bool) {
        guard let layer = view.layer else { return }
        layer.removeAnimation(forKey: "jiggle")
        view.setFrameOrigin(view.frame.origin)
        if on {
            let a = CAKeyframeAnimation(keyPath: "transform.rotation.z")
            a.values = [-0.03, 0.03, -0.03]
            a.duration = 0.28
            a.repeatCount = .infinity
            layer.add(a, forKey: "jiggle")
        }
    }

    func setSelectedRing(_ on: Bool) {
        guard let layer = view.layer else { return }
        ringOn = on
        layer.borderWidth = on ? 2 : 0
        layer.borderColor = NSColor.white.withAlphaComponent(0.8).cgColor
        layer.cornerRadius = 12
    }

    override var isSelected: Bool {
        didSet { setSelectedRing(isSelected) }
    }

    @objc func deleteTapped() {
        overlay?.deleteTapped(viewIndex: viewIndex)
    }
}

// MARK: Overlay principale

final class LauncherOverlay: NSObject,
    NSCollectionViewDataSource, NSCollectionViewDelegate,
    NSSearchFieldDelegate {

    let db = LaunchDB()
    var window: LPWindow!
    var collection: NSCollectionView!
    var searchField: NSSearchField!
    var dotsStack = NSStackView()
    var prevBtn: NSButton!
    var nextBtn: NSButton!
    var backBtn: NSButton!
    var folderTitleField: NSTextField!
    var hintLabel = NSTextField(labelWithString: "")

    var bgImageView = NSImageView()
    var arrowsAllowed = false
    var page = 0
    var pageSize = 35
    var searching = ""
    var folderGlobal: Int? = nil   // indice globale cartella aperta
    var jiggling = false
    var optionJiggle = false
    var keyboardIndex: Int? = nil
    var pressWork: DispatchWorkItem?
    var pendingLaunch: DispatchWorkItem?
    var dragFlipTimer: Timer?
    var lastFlip = Date.distantPast

    // MARK: Costruzione

    override init() {
        super.init()
        guard let screen = NSScreen.main else { fatalError("no screen") }
        let frame = screen.frame
        window = LPWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.overlay = self
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false

        // Sfondo = wallpaper reale blurrato (come il vecchio LP), non un grigio finto
        let container = NSView(frame: NSRect(origin: .zero, size: frame.size))
        container.autoresizingMask = [.width, .height]
        window.contentView = container
        window.acceptsMouseMovedEvents = true
        bgImageView.frame = NSRect(origin: .zero, size: frame.size)
        bgImageView.imageScaling = .scaleAxesIndependently
        bgImageView.autoresizingMask = [.width, .height]
        container.addSubview(bgImageView)

        let dim = NSView(frame: NSRect(origin: .zero, size: frame.size))
        dim.wantsLayer = true
        dim.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.30).cgColor
        dim.autoresizingMask = [.width, .height]
        container.addSubview(dim)

        computePageSize()

        // Ricerca in alto
        searchField = NSSearchField(frame: NSRect(x: (frame.width - 280) / 2, y: frame.height - 64, width: 280, height: 30))
        searchField.placeholderString = "Cerca"
        searchField.delegate = self
        searchField.target = self
        searchField.action = #selector(searchChanged)
        searchField.focusRingType = .none
        container.addSubview(searchField)

        // Indietro (modalità cartella) + titolo cartella
        backBtn = NSButton(title: "‹ Tutte le app", target: self, action: #selector(closeFolder))
        backBtn.bezelStyle = .rounded
        backBtn.frame = NSRect(x: 28, y: frame.height - 66, width: 130, height: 30)
        backBtn.isHidden = true
        container.addSubview(backBtn)
        folderTitleField = NSTextField(frame: NSRect(x: (frame.width - 300) / 2, y: frame.height - 104, width: 300, height: 26))
        folderTitleField.isEditable = true
        folderTitleField.isBordered = false
        folderTitleField.drawsBackground = false
        folderTitleField.alignment = .center
        folderTitleField.font = .boldSystemFont(ofSize: 18)
        folderTitleField.textColor = .white
        folderTitleField.target = self
        folderTitleField.action = #selector(folderRenamed)
        folderTitleField.isHidden = true
        container.addSubview(folderTitleField)

        // Griglia
        let layout = NSCollectionViewFlowLayout()
        layout.itemSize = NSSize(width: 112, height: 134)
        layout.minimumInteritemSpacing = 10
        layout.minimumLineSpacing = 20
        layout.sectionInset = NSEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        collection = NSCollectionView(frame: .zero)
        collection.collectionViewLayout = layout
        collection.register(SlotItem.self, forItemWithIdentifier: SlotItem.id)
        collection.dataSource = self
        collection.delegate = self
        collection.isSelectable = true
        collection.allowsMultipleSelection = false
        collection.backgroundColors = [.clear]
        container.addSubview(collection)

        // Frecce pagine
        prevBtn = NSButton(title: "‹", target: self, action: #selector(prevPageBtn))
        prevBtn.font = .systemFont(ofSize: 30)
        prevBtn.bezelStyle = .inline
        prevBtn.contentTintColor = .white
        nextBtn = NSButton(title: "›", target: self, action: #selector(nextPageBtn))
        nextBtn.font = .systemFont(ofSize: 30)
        nextBtn.bezelStyle = .inline
        nextBtn.contentTintColor = .white
        container.addSubview(prevBtn)
        container.addSubview(nextBtn)

        // Pallini
        dotsStack.orientation = .horizontal
        dotsStack.spacing = 8
        container.addSubview(dotsStack)

        hintLabel.stringValue = "Trascina per riordinare · Tieni premuto o ⌥ per modificare · Esc per chiudere"
        hintLabel.font = .systemFont(ofSize: 11)
        hintLabel.textColor = .white.withAlphaComponent(0.55)
        hintLabel.alignment = .center
        container.addSubview(hintLabel)

        layoutGrid()
    }

    func computePageSize() {
        // Come il riferimento: 7 colonne, 5 righe (4 su schermi bassi)
        guard let screen = NSScreen.main else { return }
        let rows = screen.frame.height >= 850 ? 5 : 4
        pageSize = 7 * rows
        db.currentPageSize = pageSize
    }

    /// Screenshot del desktop blurrato (finestra nascosta durante la cattura).
    func updateBackground() {
        guard let screen = NSScreen.main else { return }
        bgImageView.frame = NSRect(origin: .zero, size: screen.frame.size)
        if let shot = CGWindowListCreateImage(.null, .optionOnScreenOnly, kCGNullWindowID, .bestResolution) {
            let base = CIImage(cgImage: shot)
            guard let f = CIFilter(name: "CIGaussianBlur") else { return }
            f.setValue(base.clampedToExtent(), forKey: kCIInputImageKey)
            f.setValue(28, forKey: kCIInputRadiusKey)
            if let out = f.outputImage {
                let ctx = CIContext()
                if let cg = ctx.createCGImage(out, from: base.extent) {
                    bgImageView.image = NSImage(cgImage: cg, size: screen.frame.size)
                }
            }
        }
    }

    func layoutGrid() {
        guard window.contentView != nil, let screen = NSScreen.main else { return }
        let fw = screen.frame.width, fh = screen.frame.height
        let gridW: CGFloat = 7 * 122
        let rows = fh >= 850 ? 5 : 4
        let gridH = CGFloat(rows) * 154
        collection.frame = NSRect(x: (fw - gridW) / 2, y: 120, width: gridW, height: gridH)
        prevBtn.frame = NSRect(x: 16, y: 120 + gridH / 2 - 25, width: 50, height: 50)
        nextBtn.frame = NSRect(x: fw - 66, y: 120 + gridH / 2 - 25, width: 50, height: 50)
        dotsStack.frame = NSRect(x: 0, y: 76, width: fw, height: 20)
        dotsStack.alignment = .centerY
        hintLabel.frame = NSRect(x: 0, y: 40, width: fw, height: 18)
    }

    // MARK: Mostra / nascondi

    func show() {
        window.orderOut(nil)  // nascosta: lo screenshot è pulito
        updateBackground()
        computePageSize()
        db.merge(scan: db.scan(), pageSize: pageSize)
        searching = ""
        searchField.stringValue = ""
        folderGlobal = nil
        page = min(page, max(db.pages.count - 1, 0))
        setJiggle(false, sticky: true)
        reload()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func dismiss() {
        setJiggle(false, sticky: true)
        window.orderOut(nil)
    }

    // MARK: Dati vista corrente

    /// Slot visibili ora + conversione indice-vista -> globale (nil in ricerca/cartella).
    func currentSlots() -> [Slot] {
        if !searching.isEmpty {
            let q = searching
            var out: [Slot] = []
            for page in db.pages {
                for s in page {
                    if s.isFolder {
                        for c in s.children ?? [] {
                            let n = LaunchDB.displayName(forApp: c)
                            if n.localizedCaseInsensitiveContains(q) { out.append(.app(c)) }
                        }
                    } else if let p = s.path {
                        if LaunchDB.displayName(forApp: p).localizedCaseInsensitiveContains(q) {
                            out.append(s)
                        }
                    }
                }
            }
            return out
        }
        if let fg = folderGlobal {
            let flat = db.pages.flatMap { $0 }
            if fg >= 0, fg < flat.count, flat[fg].isFolder {
                return (flat[fg].children ?? []).map { Slot.app($0) }
            }
            folderGlobal = nil
        }
        guard page >= 0, page < db.pages.count else { return [] }
        return db.pages[page]
    }

    func globalIndex(forViewIndex i: Int) -> Int? {
        if !searching.isEmpty || folderGlobal != nil { return nil }
        return page * pageSize + i
    }

    func reload() {
        backBtn.isHidden = (folderGlobal == nil)
        folderTitleField.isHidden = (folderGlobal == nil)
        if let fg = folderGlobal {
            let flat = db.pages.flatMap { $0 }
            if fg < flat.count { folderTitleField.stringValue = flat[fg].name ?? "Cartella" }
        }
        collection.reloadData()
        rebuildDots()
        keyboardIndex = nil
    }

    func rebuildDots() {
        for v in dotsStack.arrangedSubviews { dotsStack.removeArrangedSubview(v); v.removeFromSuperview() }
        let n = db.pages.count
        let showDots = searching.isEmpty && folderGlobal == nil && n > 1
        dotsStack.isHidden = !showDots
        arrowsAllowed = showDots
        prevBtn.isHidden = true
        nextBtn.isHidden = true
        guard showDots else { return }
        for i in 0..<n {
            let b = NSButton(title: i == page ? "●" : "○", target: self, action: #selector(dotTapped(_:)))
            b.font = .systemFont(ofSize: 11)
            b.bezelStyle = .inline
            b.contentTintColor = .white
            b.tag = i
            dotsStack.addArrangedSubview(b)
        }
    }

    @objc func dotTapped(_ sender: NSButton) {
        page = sender.tag
        reload()
    }

    func nextPage() {
        guard searching.isEmpty, folderGlobal == nil else { return }
        if page < db.pages.count - 1 { page += 1; reload() }
    }

    func prevPage() {
        guard searching.isEmpty, folderGlobal == nil else { return }
        if page > 0 { page -= 1; reload() }
    }

    @objc func nextPageBtn() { nextPage() }
    @objc func prevPageBtn() { prevPage() }

    // MARK: Ricerca

    @objc func searchChanged() {
        searching = searchField.stringValue.trimmingCharacters(in: .whitespaces)
        reload()
    }

    func controlTextDidChange(_ obj: Notification) {
        searchChanged()
    }

    // MARK: Jiggle

    func setJiggle(_ on: Bool, sticky: Bool) {
        if !sticky { optionJiggle = on }
        let want = on || optionJiggle || stickyManual
        if want == jiggling { return }
        jiggling = want
        for item in collection.visibleItems() {
            guard let s = item as? SlotItem else { continue }
            let idx = s.viewIndex
            let slots = currentSlots()
            guard idx < slots.count else { continue }
            let slot = slots[idx]
            s.setJiggling(want && !slot.isFolder)
            s.configure(slot: slot, index: idx, jiggle: want, overlay: self)
        }
    }

    private var stickyManual = false

    func pressBegan(at point: NSPoint) {
        pressWork?.cancel()
        // Pressione lunga sulla griglia -> jiggle (come il vecchio LP)
        guard collection.frame.contains(point) else { return }
        let w = DispatchWorkItem { [weak self] in self?.stickyManual = true; self?.setJiggle(true, sticky: false) }
        pressWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: w)
    }

    func pressEnded() {
        pressWork?.cancel()
        pressWork = nil
    }

    // MARK: Tasti

    /// Ritorna true se il tasto è stato consumato.
    func handleKey(_ event: NSEvent) -> Bool {
        let code = event.keyCode
        if code == 53 { // Esc
            if !searching.isEmpty { searching = ""; searchField.stringValue = ""; reload(); return true }
            if folderGlobal != nil { closeFolder(); return true }
            if jiggling { stickyManual = false; setJiggle(false, sticky: false); return true }
            dismiss()
            return true
        }
        if code == 36 || code == 76 { // Invio: lancia selezionato
            if let k = keyboardIndex { activate(viewIndex: k); return true }
            let slots = currentSlots()
            if slots.count == 1 { activate(viewIndex: 0); return true }
            return true
        }
        if [123, 124, 125, 126].contains(code) { // frecce: sposta evidenziazione
            moveHighlight(code: code)
            return true
        }
        // Dattiloscritto -> va nella ricerca (come il vecchio LP)
        if let chars = event.characters, chars.count == 1,
           !event.modifierFlags.contains(.command),
           !event.modifierFlags.contains(.control) {
            let scalar = chars.unicodeScalars.first!.value
            if scalar >= 32, scalar != 127 {
                if window.firstResponder != searchField.currentEditor() {
                    searchField.becomeFirstResponder()
                }
                searchField.stringValue += chars
                searchChanged()
                return true
            }
        }
        return false
    }

    private    func gridCols() -> Int { 7 }

    /// Frecce pagine solo quando il mouse è ai bordi (come il vecchio LP).
    func hoverUpdate(at p: NSPoint) {
        guard arrowsAllowed, let w = window?.frame.width else {
            prevBtn.isHidden = true; nextBtn.isHidden = true; return
        }
        let near = p.x < 90 || p.x > w - 90
        prevBtn.isHidden = !near
        nextBtn.isHidden = !near
    }

    func moveHighlight(code: UInt16) {
        let slots = currentSlots()
        guard !slots.isEmpty else { return }
        let cols = gridCols()
        var k = keyboardIndex ?? -1
        switch code {
        case 123: k = (k <= 0) ? slots.count - 1 : k - 1       // ←
        case 124: k = (k < 0 || k >= slots.count - 1) ? 0 : k + 1 // →
        case 125: k = (k < 0) ? 0 : min(k + cols, slots.count - 1) // ↓
        case 126: k = (k < 0) ? 0 : max(k - cols, 0)              // ↑
        default: break
        }
        keyboardIndex = k
        collection.deselectAll(nil)
        collection.selectionIndexPaths = [IndexPath(item: k, section: 0)]
        if let item = collection.item(at: IndexPath(item: k, section: 0)) as? SlotItem {
            item.setSelectedRing(true)
        }
    }

    // MARK: Attivazione / lancio

    func activate(viewIndex i: Int) {
        let slots = currentSlots()
        guard i >= 0, i < slots.count else { return }
        let slot = slots[i]
        if slot.isFolder {
            openFolder(slot: slot, viewIndex: i)
            return
        }
        guard let path = slot.path else { return }
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path),
            configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
        dismiss()
    }

    // Click singolo lancia (come il vecchio LP), ma aspetta per non partire durante un drag.
    func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
        guard let first = indexPaths.first else { return }
        pendingLaunch?.cancel()
        let w = DispatchWorkItem { [weak self] in
            guard let self, !self.dragInProgress else { return }
            self.keyboardIndex = first.item
            self.activate(viewIndex: first.item)
        }
        pendingLaunch = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22, execute: w)
    }

    // MARK: Cartelle

    func openFolder(slot: Slot, viewIndex i: Int) {
        if !searching.isEmpty || folderGlobal != nil { return }
        guard let g = globalIndex(forViewIndex: i) else { return }
        folderGlobal = g
        setJiggle(false, sticky: true)
        stickyManual = false
        reload()
    }

    @objc func closeFolder() {
        folderGlobal = nil
        reload()
    }

    @objc func folderRenamed() {
        guard let fg = folderGlobal else { return }
        db.renameFolder(atGlobal: fg, name: folderTitleField.stringValue)
        reload()
    }

    // MARK: Elimina (× in jiggle)

    func deleteTapped(viewIndex i: Int) {
        let slots = currentSlots()
        guard i >= 0, i < slots.count else { return }
        if let fg = folderGlobal {
            // In cartella: × rimuove l'app dalla cartella (torna nella griglia)
            guard let path = slots[i].path else { return }
            extractFromFolder(folderGlobal: fg, childPath: path)
            return
        }
        guard let g = globalIndex(forViewIndex: i) else { return }
        let flat = db.pages.flatMap { $0 }
        guard g < flat.count else { return }
        let slot = flat[g]
        if slot.isFolder {
            db.removeFolder(atGlobal: g)  // sciogli: le app tornano nella griglia
            reload()
            return
        }
        guard let path = slot.path else { return }
        let name = LaunchDB.displayName(forApp: path)
        let alert = NSAlert()
        alert.messageText = "Eliminare “\(name)”?"
        alert.informativeText = "Verrà spostata nel Cestino, come nel vecchio Launchpad."
        alert.addButton(withTitle: "Sposta nel Cestino")
        alert.addButton(withTitle: "Annulla")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            var trashURL: NSURL?
            try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: &trashURL)
            db.removeApp(path: path)
            page = min(page, max(db.pages.count - 1, 0))
            reload()
        } catch {
            let err = NSAlert()
            err.messageText = "Impossibile eliminare “\(name)”"
            err.informativeText = error.localizedDescription + "\n(Le app di sistema non si possono eliminare.)"
            err.runModal()
        }
    }

    func extractFromFolder(folderGlobal fg: Int, childPath: String) {
        var flat = db.pages.flatMap { $0 }
        guard fg >= 0, fg < flat.count, flat[fg].isFolder else { return }
        flat[fg].children = (flat[fg].children ?? []).filter { $0 != childPath }
        flat.append(.app(childPath))
        var out: [Slot] = []
        for s in flat {
            if s.isFolder, (s.children ?? []).count < 2 {
                (s.children ?? []).forEach { out.append(.app($0)) }
            } else { out.append(s) }
        }
        db.repack(out)
        reload()
    }

    // MARK: Icona cartella (mini-griglia 2x2)

    static func folderIcon(children: [String]) -> NSImage {
        let size = NSSize(width: 72, height: 72)
        let img = NSImage(size: size)
        img.lockFocus()
        let bg = NSBezierPath(roundedRect: NSRect(origin: .zero, size: size), xRadius: 16, yRadius: 16)
        NSColor(white: 1, alpha: 0.28).setFill()
        bg.fill()
        let kids = Array(children.prefix(4))
        for (i, path) in kids.enumerated() {
            let icon = LaunchDB.icon(forApp: path, size: 64)
            let col = i % 2, row = i / 2
            // riga 0 in alto
            let r = NSRect(x: 8 + col * 30, y: 36 - row * 30, width: 28, height: 28)
            icon.draw(in: r)
        }
        img.unlockFocus()
        return img
    }

    // MARK: - DataSource

    func numberOfSections(in collectionView: NSCollectionView) -> Int { 1 }

    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
        currentSlots().count
    }

    func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        let item = collectionView.makeItem(withIdentifier: SlotItem.id, for: indexPath) as! SlotItem
        let slots = currentSlots()
        if indexPath.item < slots.count {
            item.configure(slot: slots[indexPath.item], index: indexPath.item, jiggle: jiggling, overlay: self)
        }
        return item
    }

    // MARK: - Drag & drop (reorder + crea cartelle + cambio pagina ai bordi)

    private var dragInProgress = false

    func collectionView(_ collectionView: NSCollectionView, canDragItemsAt indexes: IndexSet, with event: NSEvent) -> Bool {
        !searching.isEmpty || folderGlobal != nil ? false : true
    }

    func collectionView(_ collectionView: NSCollectionView, writeItemsAt indexes: IndexSet, to pasteboard: NSPasteboard) -> Bool {
        guard let first = indexes.first else { return false }
        pasteboard.declareTypes([SlotDragType], owner: nil)
        pasteboard.setString(String(first), forType: SlotDragType)
        return true
    }

    func collectionView(_ collectionView: NSCollectionView, draggingSession session: NSDraggingSession, willBeginAt screenPoint: NSPoint, forItemsAt indexes: IndexSet) {
        dragInProgress = true
        pendingLaunch?.cancel()
        pressWork?.cancel()
        dragFlipTimer?.invalidate()
        dragFlipTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            self?.dragEdgeFlip()
        }
    }

    func collectionView(_ collectionView: NSCollectionView, draggingSession session: NSDraggingSession, endedAt screenPoint: NSPoint, byOperation operation: NSDragOperation) {
        dragInProgress = false
        dragFlipTimer?.invalidate()
        dragFlipTimer = nil
    }

    /// Trascina verso il bordo -> cambia pagina (come il vecchio LP).
    func dragEdgeFlip() {
        guard folderGlobal == nil, searching.isEmpty else { return }
        guard Date().timeIntervalSince(lastFlip) > 0.8 else { return }
        let m = NSEvent.mouseLocation
        let f = window.frame
        if m.x > f.maxX - 60, page < db.pages.count - 1 {
            page += 1; lastFlip = Date(); reload()
        } else if m.x < f.minX + 60, page > 0 {
            page -= 1; lastFlip = Date(); reload()
        }
    }

    func collectionView(_ collectionView: NSCollectionView, validateDrop draggingInfo: NSDraggingInfo, proposedIndexPath proposedDropIndexPath: AutoreleasingUnsafeMutablePointer<NSIndexPath>, dropOperation proposedDropOperation: UnsafeMutablePointer<NSCollectionView.DropOperation>) -> NSDragOperation {
        guard searching.isEmpty, folderGlobal == nil else { return [] }
        guard draggingInfo.draggingPasteboard.availableType(from: [SlotDragType]) != nil else { return [] }
        if proposedDropOperation.pointee == .on,
           let ip = proposedDropIndexPath.pointee as IndexPath?,
           ip.item < currentSlots().count {
            return .copy  // sopra un'icona -> cartella
        }
        proposedDropOperation.pointee = .before
        return .move
    }

    func collectionView(_ collectionView: NSCollectionView, acceptDrop draggingInfo: NSDraggingInfo, indexPath: IndexPath, dropOperation: NSDragOperation) -> Bool {
        guard searching.isEmpty, folderGlobal == nil else { return false }
        guard let s = draggingInfo.draggingPasteboard.string(forType: SlotDragType),
              let fromItem = Int(s) else { return false }
        guard let fromGlobal = globalIndex(forViewIndex: fromItem) else { return false }
        if dropOperation == .copy {
            guard let toGlobal = globalIndex(forViewIndex: indexPath.item),
                  toGlobal != fromGlobal else { return false }
            pendingLaunch?.cancel()
            db.makeFolder(draggedGlobal: fromGlobal, onTargetGlobal: toGlobal)
            reload()
            return true
        } else {
            var toGlobal = page * pageSize + indexPath.item
            if fromGlobal < toGlobal { toGlobal -= 1 }
            guard toGlobal != fromGlobal else { return false }
            pendingLaunch?.cancel()
            db.moveGlobal(from: fromGlobal, to: toGlobal)
            reload()
            return true
        }
    }
}
