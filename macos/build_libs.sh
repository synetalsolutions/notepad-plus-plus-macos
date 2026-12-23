#!/bin/bash
# Builds Scintilla (Cocoa backend) and Lexilla static libraries for macOS.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/macos/build"
OBJ="$OUT/obj"
mkdir -p "$OBJ" "$OUT/lib"
ARCH="${ARCH:-arm64}"
ARCHS="-arch $ARCH"
CXXFLAGS="$ARCHS -mmacosx-version-min=12.0 -std=c++20 -O2 -DNDEBUG -fvisibility=hidden -Wno-deprecated-declarations"

# ---------- Scintilla ----------
SCI="$ROOT/scintilla"
mkdir -p "$OBJ/scintilla"
compile() {
  local src="$1"; shift
  local out="$1"; shift
  if [[ ! -f "$out" || "$src" -nt "$out" ]]; then
    clang++ $CXXFLAGS "$@" -c "$src" -o "$out"
  fi
}
for f in "$SCI"/src/*.cxx; do
  b="$(basename "$f" .cxx)"
  compile "$f" "$OBJ/scintilla/$b.o" -I"$SCI/include" -I"$SCI/src"
done
for f in "$SCI"/cocoa/*.mm; do
  b="$(basename "$f" .mm)"
  compile "$f" "$OBJ/scintilla/$b.o" -I"$SCI/include" -I"$SCI/src" -I"$SCI/cocoa" -fobjc-arc -Wno-deprecated-declarations
done
libtool -static -o "$OUT/lib/libscintilla.a" "$OBJ"/scintilla/*.o 2>/dev/null

# ---------- Lexilla ----------
LEX="$ROOT/lexilla"
mkdir -p "$OBJ/lexilla"
for f in "$LEX"/src/Lexilla.cxx "$LEX"/lexlib/*.cxx "$LEX"/lexers/*.cxx; do
  b="$(basename "$f" .cxx)"
  compile "$f" "$OBJ/lexilla/$b.o" -I"$LEX/include" -I"$SCI/include" -I"$LEX/lexlib" -I"$ROOT/macos/compat"
done
libtool -static -o "$OUT/lib/liblexilla.a" "$OBJ"/lexilla/*.o 2>/dev/null
echo "Built: $OUT/lib/libscintilla.a $OUT/lib/liblexilla.a"
