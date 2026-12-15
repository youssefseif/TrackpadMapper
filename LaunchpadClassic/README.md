# LaunchpadClassic — il vecchio Launchpad di macOS

Replica del Launchpad classico (prima di Tahoe) in `/Applications/LaunchpadClassic.app`.
Overlay fullscreen con blur, griglia icone, pagine, ricerca, cartelle e jiggle.

## Caratteristiche del vecchio Launchpad (tutte presenti)
- **Overlay fullscreen** con sfondo blur sopra tutto (menu bar e Dock coperti)
- **Griglia icone + nomi**, più pagine con **pallini**, frecce ‹ ›, frecce tastiera e swipe trackpad
- **Ricerca** in alto: filtra digitando (basta iniziare a scrivere, come l'originale)
- **Click singolo lancia** l'app e chiude l'overlay; click su cartella la apre
- **Trascina per riordinare**, anche **tra pagine** (trascina verso il bordo)
- **Trascina un'icona sopra un'altra → cartella**; trascina dentro/× per gestire i contenuti; titolo cartella rinominabile
- **Jiggle**: tieni premuto o tieni ⌥ → icone ballano + **× per cestinare** (solo app non di sistema, con conferma; le app di sistema non hanno ×)
- **Utility raggruppate** in cartella "Utility" al primo avvio
- **Esc** chiude (prima ricerca/cartella/jiggle, poi overlay); click Dock riapre
- Ordine e cartelle **salvati**, nuove app accodate all'ultima pagina

## Avvio / reinstallo
```bash
cd LaunchpadClassic
./avvia.sh        # ricompila + reinstalla in /Applications + avvia
```

## Note oneste
- Non mostra il Finder (come l'originale) né le web-app duplicate
- Il cambio pagina durante il drag richiede di tenere l'icona sul bordo ~1s
- Primo avvio: Gatekeeper potrebbe chiedere "Apri comunque" (firma ad-hoc)
