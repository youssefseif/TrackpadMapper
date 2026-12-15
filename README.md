# TrackpadMapper v2.2.0 — rilevamento hardware globale (stile Glide)

## Build e installazione

Richiede macOS 13+ e Swift 5.9+ (Xcode Command Line Tools bastano).

```sh
./avvia.sh
```

Lo script compila in release, crea il bundle, firma con requisito stabile
(`=designated => identifier "com.trackpadmapper.app"`) e installa in
`/Applications/TrackpadMapper.app`. L'icona resta solo nella barra dei menu.

## Licenza

MIT. Il lettore raw del trackpad (`Sources/CMultitouch/`) è derivato da
[Glide](https://github.com/Vatsal057/Glide) (MIT) di Vatsal Garg.

> Riconoscimenti: il lettore raw del trackpad (`Sources/CMultitouch/`) è
> derivato da [Glide](https://github.com/Vatsal057/Glide) (MIT) di Vatsal Garg.
> Come Glide, l'app ora legge il trackpad a livello hardware via
> `MultitouchSupport.framework` (dlopen, nessun link diretto): conte dita
> VERE, funzionamento in background senza focus, edge slider in millimetri
> reali e disattivazione dei gesti di sistema in conflitto con ripristino.

App macOS nativa in **/Applications/TrackpadMapper.app**. Nessuna lista predefinita:
sei tu ad aggiungere solo i gesti che vuoi, con **＋ Aggiungi gesto…**.

## Aggiungere un gesto (stile BTT: Trackpad → Add Trigger)
1. Premi **＋ Aggiungi gesto…** e scegli dal menu: pinch/rotate/swipe/tap/click/tiptap
   oppure **🌊 FLUIDI / CONTINUI** (13 varianti).
2. Nel riquadro **2 · Riprogramma** scegli l'azione, scrivi il valore se ha `…`,
   rinomina pure il gesto se vuoi. Tutto si salva mentre scrivi.
3. **▶️ Prova azione** per testarla, poi falla dal vivo nel riquadro viola.
4. Per toglierla: **🗑️ Elimina gesto**. Per fermarla senza eliminarla: **⛔ Ferma**.

Solo i gesti in lista eseguono azioni. Quelli non aggiunti non fanno nulla qui.

## Gesti fluidi / continui (13)
Swipe continuo 3/4/5 dita · Pinch continuo · Rotazione continua ·
 Bordi (sx/dx/alto/basso) a 1 o 2 dita.

Ogni trigger fluido ha:
- **All'inizio**: azione una volta superata la soglia di movimento
- **Mentre si muove**: binding continuo — 🔊 Volume segue movimento,
  🔆 Luminosità segue movimento, 💻 Shell col valore (`$TRIGGER_VALUE` 0…100,
  `$TRIGGER_DELTA`), oppure qualsiasi azione discreta ripetuta in base alla distanza
- **Alla fine**: azione quando alzi l'ultimo dito (se c'era stato l'inizio,
  le interruzioni non la eseguono)
- **Asse** (auto/verticale/orizzontale, per gli swipe), **Inverti direzione**,
  **Inizio dopo** (soglia), **0→100 ogni** (sensibilità), **Max/sec**

Esempio volume: aggiungi *Swipe continuo 3 dita* → Mentre si muove = Volume,
trascina su/giù con 3 dita. Il volume parte da quello corrente.

Note: pinch/rotazione continui richiedono Zoom/Rotazione attivi in
Impostazioni → Trackpad. Lo scroll classico a 2 dita resta sempre del sistema.
Se un tuo gesto non scatta, guarda il riquadro «⚠️ Gesti di sistema in
conflitto»: macOS mangia quei gesti prima dell'app — disattivali da lì
(richiede killall Dock, ripristino esatto garantito) oppure da Impostazioni.

## Rilevamento globale vs riquadro viola
Con il Multitouch attivo (vedi Stato generale) i gesti funzionano OVUNQUE, in
qualsiasi app, senza focus. Il riquadro viola resta per smart zoom, Force
Touch, swipe 2 dita e come monitor live. Se il Multitouch non parte (raro),
l'app torna da sola al rilevamento standard.

## Azioni al rilascio
Ogni gesto discreto può avere una seconda azione quando l'ultimo dito si alza
(es. Click 3 dita = Middle DOWN → rilascio = Middle UP, per trascinare nelle CAD).

## Catalogo azioni (50)
Fermo · Scorciatoia · Digita testo · URL / App / File · Shell · Shell col valore ·
AppleScript · Notifica · Voce · Click sx/dx/middle (+DOWN/UP) · Doppio click ·
Copia/Incolla/Taglia/Annulla/Ripeti/Salva/Seleziona/Cerca · Schede · Browser ·
Media · Volume±/Muto · Volume/Luminosità che seguono · Finestre · Mission Control/
Exposé/Desktop/Launchpad/Spotlight · Blocca/Salvaschermo/Stop/Logout/Screenshot/
Cestino/Non disturbare.

Scorciatoie/click/digitazione possono chiedere **Accessibilità**;
AppleScript chiede **Automazione** al primo uso.
