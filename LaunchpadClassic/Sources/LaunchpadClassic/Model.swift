import AppKit

// MARK: - Modello dati (vecchio Launchpad: pagine, icone, cartelle)

/// Uno slot della griglia: app oppure cartella.
struct Slot: Codable, Equatable {
    var kind: String       // "app" | "folder"
    var path: String?      // app (o app dentro cartella? no: vedi children)
    var name: String?      // nome cartella
    var children: [String]? // cartella: percorsi app

    static func app(_ path: String) -> Slot { Slot(kind: "app", path: path, name: nil, children: nil) }
    static func folder(name: String, children: [String]) -> Slot {
        Slot(kind: "folder", path: nil, name: name, children: children)
    }
    var isFolder: Bool { kind == "folder" }
}

/// Database: pagine di slot + scansione /Applications, merge, persistenza.
final class LaunchDB {
    var pages: [[Slot]] = []
    private let key = "launchpadclassic.pages.v1"

    // App di sistema mai mostrate (il vecchio Launchpad non le mostra)
    private let hiddenNames: Set<String> = ["Finder.app", "LaunchpadClassic.app"]

    struct FoundApp { var path: String; var name: String }

    init() { load() }

    // MARK: - Scansione

    func scan() -> [FoundApp] {
        let fm = FileManager.default
        var out: [FoundApp] = []
        var seen = Set<String>()
        let dirs = ["/Applications", NSHomeDirectory() + "/Applications",
                    "/System/Applications", "/Applications/Utilities"]
        for dir in dirs {
            guard let items = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for name in items where name.hasSuffix(".app") {
                if hiddenNames.contains(name) { continue }
                let path = dir + "/" + name
                if seen.contains(path) { continue }
                seen.insert(path)
                let display = fm.displayName(atPath: path)
                out.append(FoundApp(path: path, name: display))
            }
        }
        out.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return out
    }

    // MARK: - Merge scansione -> pagine (mantiene ordine e cartelle)

    func merge(scan: [FoundApp], pageSize: Int) {
        let found = Set(scan.map { $0.path })
        // Rimuovi sparite (anche dentro le cartelle), sciogli cartelle vuote
        var kept: [Slot] = []
        for page in pages {
            for s in page {
                if s.isFolder {
                    let kids = (s.children ?? []).filter { found.contains($0) }
                    if kids.count >= 2 { kept.append(.folder(name: s.name ?? "Cartella", children: kids)) }
                    else { kids.forEach { kept.append(.app($0)) }  // 0-1 figli: sciogli
                    }
                } else if let p = s.path, found.contains(p) {
                    kept.append(s)
                }
            }
        }
        // Aggiungi nuove in coda (Utility/*.app raggruppate in cartella "Utility")
        let existing = Set(kept.flatMap { s -> [String] in
            s.isFolder ? (s.children ?? []) : (s.path.map { [$0] } ?? [])
        })
        var fresh = scan.map { $0.path }.filter { !existing.contains($0) }
        var utilKids = fresh.filter { $0.hasPrefix("/Applications/Utilities/") }
        // Se esiste già una cartella Other, accoda lì (come il vecchio LP)
        if let ui = kept.firstIndex(where: { $0.isFolder && $0.name == "Other" }) {
            kept[ui].children = (kept[ui].children ?? []) + utilKids
            fresh.removeAll { utilKids.contains($0) }
            utilKids = []
        } else if utilKids.count >= 2 {
            kept.append(.folder(name: "Other", children: utilKids))
            fresh.removeAll { utilKids.contains($0) }
        }
        fresh.forEach { kept.append(.app($0)) }
        // Prima installazione: niente pagine salvate -> tutto da scansione
        pages = stride(from: 0, to: kept.count, by: max(pageSize, 1)).map {
            Array(kept[$0..<min($0 + max(pageSize, 1), kept.count)])
        }
        if pages.isEmpty { pages = [[]] }
        save()
    }

    // MARK: - Operazioni

    /// Sposta lo slot (indice globale) in una nuova posizione globale.
    func moveGlobal(from: Int, to: Int) {
        var flat = pages.flatMap { $0 }
        guard from >= 0, from < flat.count, to >= 0, to <= flat.count, from != to else { return }
        let s = flat.remove(at: from)
        flat.insert(s, at: min(to, flat.count))
        repack(flat)
    }

    /// Crea cartella: trascinato (globale) sopra target (globale).
    func makeFolder(draggedGlobal: Int, onTargetGlobal: Int) {
        var flat = pages.flatMap { $0 }
        guard draggedGlobal >= 0, draggedGlobal < flat.count,
              onTargetGlobal >= 0, onTargetGlobal < flat.count,
              draggedGlobal != onTargetGlobal else { return }
        let dragged = flat[draggedGlobal]
        // Raccogli percorsi
        let draggedPaths: [String] = dragged.isFolder ? (dragged.children ?? []) : (dragged.path.map { [$0] } ?? [])
        guard !draggedPaths.isEmpty else { return }
        flat.remove(at: draggedGlobal)
        let adjTarget = draggedGlobal < onTargetGlobal ? onTargetGlobal - 1 : onTargetGlobal
        guard adjTarget >= 0, adjTarget < flat.count else { return }
        if flat[adjTarget].isFolder {
            var kids = flat[adjTarget].children ?? []
            for p in draggedPaths where !kids.contains(p) { kids.append(p) }
            flat[adjTarget].children = kids
        } else if let tp = flat[adjTarget].path {
            let kids = [tp] + draggedPaths.filter { $0 != tp }
            flat[adjTarget] = .folder(name: folderName(for: tp), children: kids)
        }
        repack(flat)
    }

    func folderName(for appPath: String) -> String {
        let base = (appPath as NSString).lastPathComponent.replacingOccurrences(of: ".app", with: "")
        return base.isEmpty ? "Cartella" : base
    }

    /// Rimuove un'app (dopo averla cestinata) o scioglie una cartella.
    func removeApp(path: String) {
        var flat = pages.flatMap { $0 }
        for i in flat.indices {
            if flat[i].isFolder {
                flat[i].children = (flat[i].children ?? []).filter { $0 != path }
            }
        }
        flat.removeAll { !$0.isFolder && $0.path == path }
        // Sciogli cartelle rimaste con <2 figli
        var out: [Slot] = []
        for s in flat {
            if s.isFolder, (s.children ?? []).count < 2 {
                (s.children ?? []).forEach { out.append(.app($0)) }
            } else { out.append(s) }
        }
        repack(out)
    }

    func removeFolder(atGlobal index: Int) {
        var flat = pages.flatMap { $0 }
        guard index >= 0, index < flat.count, flat[index].isFolder else { return }
        let kids = flat[index].children ?? []
        flat.remove(at: index)
        flat.insert(contentsOf: kids.map { Slot.app($0) }, at: min(index, flat.count))
        repack(flat)
    }

    func renameFolder(atGlobal index: Int, name: String) {
        var flat = pages.flatMap { $0 }
        guard index >= 0, index < flat.count, flat[index].isFolder else { return }
        flat[index].name = name.isEmpty ? "Cartella" : name
        repack(flat)
    }

    /// Indice globale di uno slot (pagina, indice) .
    func globalIndex(page: Int, item: Int, pageSize: Int) -> Int {
        page * pageSize + item
    }

    func repack(_ flat: [Slot]) {
        let n = currentPageSize
        pages = stride(from: 0, to: max(flat.count, 1), by: n).map {
            Array(flat[$0..<min($0 + n, flat.count)])
        }
        if pages.isEmpty { pages = [[]] }
        // Rimuovi pagine vuote in coda (ma tienine almeno una)
        while pages.count > 1, pages.last?.isEmpty == true { pages.removeLast() }
        save()
    }

    var currentPageSize = 35

    // MARK: - Icone e nomi

    static func icon(forApp path: String, size: CGFloat = 128) -> NSImage {
        let img = NSWorkspace.shared.icon(forFile: path)
        img.size = NSSize(width: size, height: size)
        return img
    }

    static func displayName(forApp path: String) -> String {
        FileManager.default.displayName(atPath: path)
    }

    /// Le app in /System non si possono cestinare: niente × (come il vecchio LP).
    static func canDelete(path: String) -> Bool {
        !path.hasPrefix("/System/")
    }

    // MARK: - Persistenza

    func save() {
        if let d = try? JSONEncoder().encode(pages) {
            UserDefaults.standard.set(d, forKey: key)
        }
    }

    private func load() {
        if let d = UserDefaults.standard.data(forKey: key),
           let p = try? JSONDecoder().decode([[Slot]].self, from: d) {
            pages = p
        }
    }
}
