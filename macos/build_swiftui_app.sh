#!/usr/bin/env bash
# Builds the SwiftUI Notepad++.app into macos/build/Notepad++.app.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MAC="$ROOT/macos"
BUILD="$MAC/build"
if [[ -n "${MAS_BUILD:-}" ]]; then
    APP="$BUILD/Notepad Plus Plus.app"
    EXE="Notepad Plus Plus"
else
    APP="$BUILD/Notepad++.app"
    EXE="Notepad++"
fi
OBJ="$BUILD/obj/swiftui"
ARCH="${ARCH:-arm64}"
MINVER="14.0"

if [[ ! -f "$BUILD/lib/libscintilla.a" || ! -f "$BUILD/lib/liblexilla.a" ]]; then
    echo "Building Scintilla/Lexilla first..."
    "$MAC/build_libs.sh"
fi

if [[ ! -d "$MAC/Resources/Icons" || $(ls "$MAC/Resources/Icons" 2>/dev/null | wc -l | tr -d ' ') -lt 10 ]]; then
    echo "Generating UI assets from upstream Notepad++ resources..."
    python3 "$MAC/tools/gen_ui_assets.py"
fi

mkdir -p "$OBJ/support" "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/PlugIns"
mkdir -p "$APP/Contents/Resources/themes" "$APP/Contents/Resources/APIs" "$APP/Contents/Resources/userDefineLangs" "$APP/Contents/Resources/functionList"

echo "Compiling ObjC++ engine support..."
for name in NppConfig NppEditor NppDocument; do
    src="$MAC/src/$name.mm"
    out="$OBJ/support/$name.o"
    if [[ ! -f "$out" || "$src" -nt "$out" || -n "$REBUILD" ]]; then
        clang++ -arch "$ARCH" -mmacosx-version-min="$MINVER" -std=c++20 -fobjc-arc -O1 -g \
            -Wno-deprecated-declarations \
            -I"$MAC/src" -I"$ROOT/scintilla/include" -I"$ROOT/scintilla/cocoa" -I"$ROOT/lexilla/include" \
            -c "$src" -o "$out"
    fi
done

echo "Compiling SwiftUI sources..."
SDK="$(xcrun --sdk macosx --show-sdk-path)"
SWIFT_EXTRA=()
if [[ -n "${MAS_BUILD:-}" ]]; then SWIFT_EXTRA=(-D MAS_BUILD); fi
swiftc -swift-version 5 -target "${ARCH}-apple-macos${MINVER}" -sdk "$SDK" -O -g -module-name NotepadPlus "${SWIFT_EXTRA[@]}" \
    -import-objc-header "$MAC/swiftui/NotepadBridge.h" \
    -I"$MAC/src" -I"$MAC/sdk" -I"$ROOT/scintilla/include" \
    -framework SwiftUI -framework AppKit -framework Cocoa -framework CryptoKit \
    -framework CoreText -framework QuartzCore -framework CoreFoundation -lc++ \
    "$MAC"/swiftui/*.swift "$OBJ"/support/*.o \
    "$BUILD/lib/libscintilla.a" "$BUILD/lib/liblexilla.a" \
    -o "$APP/Contents/MacOS/$EXE"

# swiftc -g emits a .dSYM next to the binary; never ship it inside the app bundle.
rm -rf "$APP/Contents/MacOS/"*.dSYM

echo "Copying resources..."
if [[ -n "${MAS_BUILD:-}" ]]; then
    cp "$MAC/MAS/Info.plist" "$APP/Contents/Info.plist"
else
    cp "$MAC/swiftui/Info.plist" "$APP/Contents/Info.plist"
fi
cp "$ROOT/PowerEditor/src/langs.model.xml" "$APP/Contents/Resources/"
cp "$ROOT/PowerEditor/src/stylers.model.xml" "$APP/Contents/Resources/"
cp "$ROOT"/PowerEditor/installer/themes/*.xml "$APP/Contents/Resources/themes/" 2>/dev/null || true
cp "$ROOT"/PowerEditor/installer/APIs/*.xml "$APP/Contents/Resources/APIs/" 2>/dev/null || true
cp "$ROOT"/PowerEditor/bin/userDefineLangs/*.xml "$APP/Contents/Resources/userDefineLangs/" 2>/dev/null || true
cp -R "$ROOT"/PowerEditor/installer/functionList/* "$APP/Contents/Resources/functionList/" 2>/dev/null || true
rm -rf "$APP/Contents/Resources/Icons"
cp -R "$MAC/Resources/Icons" "$APP/Contents/Resources/Icons"
[[ -f "$MAC/Resources/AppIcon.icns" ]] && cp "$MAC/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
if [[ -d "$MAC/Resources/DocumentIcons" ]]; then
    cp "$MAC/Resources/DocumentIcons/"*.icns "$APP/Contents/Resources/"
fi

# Strip extended attributes (quarantine, Finder info) — not allowed in App Store/TestFlight builds.
xattr -cr "$APP" 2>/dev/null || true

echo "Building native plugins..."
clang -arch "$ARCH" -mmacosx-version-min="$MINVER" -dynamiclib -O2 -I"$MAC/sdk" \
    -o "$APP/Contents/PlugIns/WordCountPlugin.dylib" "$MAC/plugins-src/WordCountPlugin.c"

if [[ -z "${MAS_BUILD:-}" ]]; then
    codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true
fi
echo "Built: $APP"
