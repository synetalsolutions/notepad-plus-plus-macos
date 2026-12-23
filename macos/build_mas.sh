#!/usr/bin/env bash
# Builds a Mac App Store (sandboxed) Notepad++.app + .pkg.
# Requires:
#   MAS_PROFILE         path to the MAC_APP_STORE .mobileprovision
#                       (default: macos/build/MAS/NotepadPlusPlus.provisionprofile)
#   MAS_SIGN_IDENTITY   Apple Distribution identity
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MAC="$ROOT/macos"
BUILD="$MAC/build"
APP="$BUILD/Notepad Plus Plus.app"
ARCH="${ARCH:-arm64}"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$MAC/MAS/Info.plist")"
IDENTITY="${MAS_SIGN_IDENTITY:-Apple Distribution: Synetal Solutions Private Limited (N26U5YVW9L)}"
INSTALLER_IDENTITY="${MAS_INSTALLER_IDENTITY:-3rd Party Mac Developer Installer: Synetal Solutions Private Limited (N26U5YVW9L)}"
PROFILE="${MAS_PROFILE:-$BUILD/MAS/NotepadPlusPlus.provisionprofile}"
PKG="$BUILD/NotepadPlusPlus-${VERSION}-macos-${ARCH}-appstore.pkg"

if [[ ! -f "$PROFILE" ]]; then
    echo "Missing Mac App Store provisioning profile: $PROFILE" >&2
    echo "Create/download a MAC_APP_STORE profile for com.synetal.notepadplusplus and set MAS_PROFILE." >&2
    exit 1
fi

echo "Building sandboxed App Store application..."
MAS_BUILD=1 ARCH="$ARCH" "$MAC/build_swiftui_app.sh"

echo "Embedding provisioning profile..."
cp "$PROFILE" "$APP/Contents/embedded.provisionprofile"
rm -rf "$APP/Contents/MacOS/"*.dSYM "$APP/Contents/Resources/"*.dSYM
# Remove extended attributes (quarantine/Finder info) — macOS App Store rejects them.
xattr -cr "$APP" 2>/dev/null || true

echo "Signing nested code and app with: $IDENTITY"
for dylib in "$APP"/Contents/PlugIns/*.dylib; do
    [[ -f "$dylib" ]] || continue
    codesign --force --timestamp --options runtime --sign "$IDENTITY" "$dylib"
done
codesign --force --timestamp --options runtime \
    --entitlements "$MAC/MAS/Notepad++.entitlements" \
    --sign "$IDENTITY" "$APP"

codesign --verify --deep --strict --verbose=2 "$APP"
echo "Signing verified."

echo "Creating installer package..."
rm -f "$PKG"
productbuild --component "$APP" /Applications --sign "$INSTALLER_IDENTITY" --timestamp "$PKG" 2>&1 || \
    productbuild --component "$APP" /Applications --sign "$INSTALLER_IDENTITY" "$PKG"

ls -lh "$PKG"
echo "Built: $PKG"
echo "App:   $APP"
