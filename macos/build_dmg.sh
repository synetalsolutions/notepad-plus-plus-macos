#!/usr/bin/env bash
# Builds a distributable macOS disk image (DMG) containing Notepad++.app and an
# Applications symlink. Output: macos/build/Notepad++-<version>-macos-<arch>.dmg
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MAC="$ROOT/macos"
BUILD="$MAC/build"
APP="$BUILD/Notepad++.app"
ARCH="${ARCH:-arm64}"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$MAC/swiftui/Info.plist" 2>/dev/null || echo 8.9.0)"
VERSION="${VERSION%%-*}"
DMG="$BUILD/Notepad++-${VERSION}-macos-${ARCH}.dmg"

if [[ -z "${SKIP_BUILD:-}" || ! -d "$APP" ]]; then
    echo "Building application..."
    ARCH="$ARCH" "$MAC/build_app.sh"
fi

if [[ ! -d "$APP" ]]; then
    echo "App bundle not found: $APP" >&2
    exit 1
fi

STAGING="$(mktemp -d)"
cleanup() { rm -rf "$STAGING"; }
trap cleanup EXIT

mkdir -p "$STAGING/Notepad++.app"
ditto "$APP" "$STAGING/Notepad++.app"
# Remove debug symbols / local leftovers from the distributed bundle.
rm -rf "$STAGING/Notepad++.app/Contents/MacOS/"*.dSYM
ln -s /Applications "$STAGING/Applications"

cat > "$STAGING/Install Notepad++.command" <<'SCRIPT'
#!/bin/bash
# One-step installer for Notepad++ for macOS.
# Copies Notepad++.app to /Applications, removes the macOS quarantine flag
# (required for ad-hoc signed builds downloaded from a browser) and opens it.
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
SRC="$DIR/Notepad++.app"
DEST="${NPP_DEST:-/Applications/Notepad++.app}"
if [[ ! -d "$SRC" ]]; then
    echo "Notepad++.app not found next to this script."
    read -r -p "Press Return to close..." _
    exit 1
fi
if pgrep -f "$DEST/Contents/MacOS/Notepad++" >/dev/null 2>&1; then
    osascript -e 'tell application "Notepad++" to quit' >/dev/null 2>&1 || true
    sleep 1
fi
rm -rf "$DEST"
ditto "$SRC" "$DEST"
xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true
xattr -dr com.apple.quarantine "$DEST/Contents" 2>/dev/null || true
echo "Installed Notepad++ to $DEST"
open "$DEST"
read -r -p "Notepad++ was installed and launched. Press Return to close this window..." _
SCRIPT
chmod +x "$STAGING/Install Notepad++.command"

cat > "$STAGING/Install.txt" <<'TXT'
Notepad++ for macOS
====================

RECOMMENDED (fixes the "is damaged and can't be opened" message)
----------------------------------------------------------------
1. Double-click "Install Notepad++.command" in this DMG.
   It copies Notepad++ into /Applications, removes the macOS quarantine
   flag and launches the app. Original data/files are not touched.

   If double-clicking does not work, open Terminal, type "bash " (with a
   space), drag "Install Notepad++.command" into the Terminal window and
   press Return.

MANUAL INSTALL
--------------
1. Drag "Notepad++" into the Applications folder.
2. Open Terminal and run (this removes the browser quarantine flag):
       xattr -dr com.apple.quarantine /Applications/Notepad++.app
3. Open Notepad++ from Applications.

WHY DOES MACOS SAY "DAMAGED"?
-----------------------------
Browsers add a quarantine flag to downloaded files. This build is
ad-hoc signed (not yet notarized with an Apple Developer ID), so when
the flag is present macOS shows "Notepad++ is damaged and can't be
opened. You should move it to the Bin." The app itself is fine -- the
steps above remove the quarantine flag. Do NOT move it to the Bin.

Alternatively, download the DMG with curl in Terminal (no quarantine):
    curl -LO https://github.com/synetalsolutions/notepad-plus-plus-macos/releases/latest/download/Notepad++-8.9.0-macos-arm64.dmg

Requirements: macOS 14.0 or later, Apple Silicon (arm64).
Self-test:   /Applications/Notepad++.app/Contents/MacOS/Notepad++ --self-test

Notepad++ is free software licensed under the GNU GPL v3.
TXT

echo "Creating DMG..."
rm -f "$DMG"
hdiutil create -volname "Notepad++" -srcfolder "$STAGING" -ov -format UDZO -fs HFS+ "$DMG" >/dev/null
# Ad-hoc sign the disk image as well.
codesign --force --sign - "$DMG" >/dev/null 2>&1 || true
( cd "$BUILD" && shasum -a 256 "$(basename "$DMG")" > "$(basename "$DMG").sha256" )
echo "Built: $DMG"
ls -lh "$DMG"
