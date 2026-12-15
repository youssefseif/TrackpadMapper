#!/bin/bash
set -e
cd "$(dirname "$0")"
swift build -c release
rm -rf TrackpadMapper.app
mkdir -p TrackpadMapper.app/Contents/MacOS
cp .build/release/TrackpadMapper TrackpadMapper.app/Contents/MacOS/TrackpadMapper
# Il bundle DEVE avere il suo Info.plist: senza, macOS non conosce il bundle
# identifier e il permesso Accessibilità si perde a ogni ricompilazione.
cp Packaging/Info.plist TrackpadMapper.app/Contents/Info.plist
mkdir -p TrackpadMapper.app/Contents/Resources
cp Packaging/AppIcon.icns TrackpadMapper.app/Contents/Resources/AppIcon.icns
# Firma ad-hoc con requisito STABILE: il permesso Accessibilità resta valido
# tra una ricompilazione e l'altra (con la sola firma ad-hoc macOS usa l'hash
# del binario, che cambia a ogni build, e il permesso va riconcesso da zero).
codesign --force --deep --sign - \
  --identifier com.trackpadmapper.app \
  -r '=designated => identifier "com.trackpadmapper.app"' \
  TrackpadMapper.app >/dev/null
# Controllo: firma valida E requisito stabile. Se manca, lo script si ferma,
# così non si installa un'app che perderebbe il permesso Accessibilità.
codesign --verify --strict TrackpadMapper.app
if ! codesign -d -r- TrackpadMapper.app 2>&1 | grep -q 'designated => identifier "com.trackpadmapper.app"'; then
  echo "ERRORE: firma senza requisito stabile. Installazione annullata." >&2
  exit 1
fi
rm -rf /Applications/TrackpadMapper.app
cp -R TrackpadMapper.app /Applications/TrackpadMapper.app
open /Applications/TrackpadMapper.app
echo "TrackpadMapper installata in /Applications e avviata."
