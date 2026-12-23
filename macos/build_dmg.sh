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

cat > "$STAGING/Install.txt" <<'TXT'
Notepad++ for macOS
====================

1. Drag "Notepad++" into the Applications folder.
2. Open Notepad++ from Applications.

On first launch macOS may warn that the app was downloaded from the
internet because this build is ad-hoc signed and not notarized.
Open System Settings > Privacy & Security and click "Open Anyway",
or run:  xattr -dr com.apple.quarantine /Applications/Notepad++.app

Requirements: macOS 14.0 or later, Apple Silicon (arm64).

Self-test:  /Applications/Notepad++.app/Contents/MacOS/Notepad++ --self-test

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
