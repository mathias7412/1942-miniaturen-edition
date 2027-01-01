#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT/build/macos"
DIST_DIR="$ROOT/dist"
APP="$BUILD_DIR/TripleA Miniaturen.app"
ARCHIVE="$DIST_DIR/TripleA-Miniaturen-macOS-universal.zip"
RELEASE_URL="https://github.com/mathias7412/1942-miniaturen-edition/releases/download/v1.2/TripleA-Miniaturen-Edition-v1.2.zip"
EXPECTED_SHA256="4bca262cc1a2a2a51f39c45f721553513e436946ca007738b9a741e46bc5f390"
REFERENCE_ZIP="${MINIATUREN_RELEASE_ZIP:-$BUILD_DIR/TripleA-Miniaturen-Edition-v1.2.zip}"

for tool in curl swift unzip shasum ditto codesign plutil lipo; do
  command -v "$tool" >/dev/null 2>&1 || { echo "Fehlendes Werkzeug: $tool" >&2; exit 1; }
done

mkdir -p "$BUILD_DIR" "$DIST_DIR"
if [ ! -f "$REFERENCE_ZIP" ]; then
  echo "Lade das geprüfte v1.2-Referenzpaket herunter ..."
  curl --fail --location --retry 2 "$RELEASE_URL" --output "$REFERENCE_ZIP"
fi
ACTUAL_SHA256="$(shasum -a 256 "$REFERENCE_ZIP" | awk '{print $1}')"
if [ "$ACTUAL_SHA256" != "$EXPECTED_SHA256" ]; then
  echo "SHA-256-Prüfung fehlgeschlagen: $ACTUAL_SHA256" >&2
  exit 1
fi
unzip -tq "$REFERENCE_ZIP"

INPUT_DIR="$BUILD_DIR/reference"
rm -rf "$INPUT_DIR" "$APP"
mkdir -p "$INPUT_DIR"
unzip -q "$REFERENCE_ZIP" -d "$INPUT_DIR"
PACKAGE="$INPUT_DIR/TripleA-Miniaturen-Edition-1.2"
for path in classes/InstallBundle.class Karten/1942/skin/skin.yml Karten/Pacific-1940/skin/skin.yml \
            Quellcode/InstallBundle.java Quellcode/Install-Logback.xml LICENSE-TripleA; do
  [ -e "$PACKAGE/$path" ] || { echo "Referenzpaket unvollständig: $path fehlt" >&2; exit 1; }
done

swift build --package-path "$ROOT" --triple arm64-apple-macosx13.0 \
  --configuration release --product TripleAMiniaturenLauncher
swift build --package-path "$ROOT" --triple x86_64-apple-macosx13.0 \
  --configuration release --product TripleAMiniaturenLauncher
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/MiniaturenEdition"
lipo -create \
  "$ROOT/.build/arm64-apple-macosx/release/TripleAMiniaturenLauncher" \
  "$ROOT/.build/x86_64-apple-macosx/release/TripleAMiniaturenLauncher" \
  -output "$APP/Contents/MacOS/triplea-miniaturen"
lipo "$APP/Contents/MacOS/triplea-miniaturen" -verify_arch arm64 x86_64
chmod 755 "$APP/Contents/MacOS/triplea-miniaturen"
cp "$ROOT/macos/Info.plist" "$APP/Contents/Info.plist"
for entry in classes Karten Quellcode LICENSE-TripleA README.md; do
  ditto "$PACKAGE/$entry" "$APP/Contents/Resources/MiniaturenEdition/$entry"
done

plutil -lint "$APP/Contents/Info.plist"
codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"
rm -f "$ARCHIVE"
ditto -c -k --keepParent "$APP" "$ARCHIVE"
unzip -tq "$ARCHIVE"

printf 'App: %s\nZIP: %s\nSHA-256 des Referenzpakets: %s\n' "$APP" "$ARCHIVE" "$ACTUAL_SHA256"
