#!/usr/bin/env bash
# Baut Tapete.app (Release) in ./build. Braucht nur Xcode bzw. die Command Line Tools.
#
#   ./scripts/build-app.sh
#   open build/Tapete.app
set -euo pipefail

cd "$(dirname "$0")/.."

APP_NAME="Tapete"
APP_DIR="build/$APP_NAME.app"

echo "🔨 Kompiliere $APP_NAME (Release) …"
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

echo "📦 Baue $APP_DIR …"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BIN_DIR/$APP_NAME" "$APP_DIR/Contents/MacOS/$APP_NAME"
cp "Support/Info.plist" "$APP_DIR/Contents/Info.plist"

echo "✍️  Signiere (ad-hoc, reicht für deinen eigenen Mac) …"
codesign --force --sign - "$APP_DIR"

echo "✅ Fertig: $APP_DIR"
echo "   Starten:      open \"$APP_DIR\""
echo "   Installieren: cp -R \"$APP_DIR\" /Applications/"
