# Notepad++ for macOS

A native **SwiftUI** macOS port of [Notepad++](https://notepad-plus-plus.org/), powered by the
original **Scintilla** (Cocoa backend) and **Lexilla** engines.

The goal is an as-close-as-possible Notepad++ replica on macOS: the same menu structure, toolbar,
dark theme palette, tab bar behaviour, status-bar fields, language definitions, style model,
themes and API files — using Apple's native frameworks (SwiftUI + AppKit) with no Windows
emulation layer.

![Notepad++ for macOS running the classic notepad4ever.cpp sample](docs/screenshot.png)

## Download

Grab the latest prebuilt installer from the
[**Releases page**](https://github.com/synetalsolutions/notepad-plus-plus-macos/releases/latest):

| File | Platform |
|---|---|
| `Notepad++-8.9.0-macos-arm64.dmg` | macOS 14+, Apple Silicon (arm64) |

Open the DMG and double-click **Install Notepad++.command** — it copies Notepad++ into
**Applications**, removes the macOS quarantine flag and launches the app.

If you prefer a manual install: drag **Notepad++** into **Applications**, then run
`xattr -dr com.apple.quarantine /Applications/Notepad++.app` in Terminal.

> **Why does macOS say "Notepad++ is damaged and can't be opened"?**
> Browsers attach a quarantine flag to downloaded files. This build is ad-hoc signed
> (not yet notarized with an Apple Developer ID), so Gatekeeper reports "damaged" until the
> quarantine flag is cleared. Do **not** move it to the Bin — use `Install Notepad++.command`
> or the `xattr` command above. Downloading via `curl` in Terminal also avoids the flag.

---

## Features

### Editor & UI
- Native SwiftUI application (`App`, `Scene`, in-window menu bar, sheets, `ObservableObject` state)
- Notepad++ replica chrome built from upstream definitions:
  - **Full menu tree** generated from `PowerEditor/src/Notepad_plus.rc` (File, Edit, Search, View,
    Encoding, Language, Settings, Tools, Macro, Run, Plugins, Window, ? — 400+ nodes)
  - **Toolbar** with upstream button order and the native macOS **Mac Editor Icons** template
    icon set (tinted automatically for light/dark and enabled/disabled states)
  - **Tab bar** with active top indicator, modified/read-only icons, close buttons, right-click
    menu (close variants, copy path, tab colors 1–5)
  - **Status bar** using Notepad++'s exact part format: `length: … lines: …`,
    `Ln: … Col: … Pos: …` / `Sel: … | …`, EOL mode, encoding, `INS`/`OVR`, language long name
  - **Dark mode palette** from `NppDarkMode.cpp`; default theme is `DarkModeDefault`
  - Native window title in Notepad++ format: `*<full path> - Notepad++`
- Tabs with drag-free management, session restore, recent files, reload from disk, move to Trash,
  rename, save all, save a copy, print
- Side panels: **Document List**, **Function List**, **Folder as Workspace**, **Document Map**
- Tools panels: **Character Panel**, **Clipboard History**, **Windows…**, **Shortcut Mapper**

### Languages, formats & encodings
- **All 96 Notepad++ languages** from `langs.model.xml` mapped to their Lexilla lexers
  (C/C++, C#, Java, JS/TS, Python, Rust, Go, HTML, XML, JSON, YAML, TOML, SQL, Markdown, and more)
- **Format support for every Notepad++ extension** — all 245 extensions from
  `langs.model.xml` map to the right language; special file names (`Makefile`, `GNUmakefile`,
  `CMakeLists.txt`, `SConstruct`, `SConscript`, `Rakefile`, `Vagrantfile`, `PKGBUILD`, …)
  are detected like upstream
- **Content-based detection** matching `Buffer.cpp`: shebangs (`sh`, `python`, `perl`, `php`,
  `ruby`, `node`) and first-line patterns (`<?xml`, `<?php`, `<html`, `<!DOCTYPE html>`)
- **Markdown** built-in via Lexilla's native Markdown lexer (`.md`, `.markdown`, `.mdown`, `.mkd`, `.mdx`)
- **Encoding support** with detection and conversion: ANSI/Windows-125x, UTF-8, UTF-8-BOM,
  UTF-16 LE/BE (BOM and no BOM heuristic), ISO-8859-x, KOI8-R/U, Macintosh, Big5, GB2312, GBK,
  Shift-JIS, EUC-KR, Windows 949, TIS-620, and OEM codepages (CP437, 737, 775, 850, 852, 855,
  857, 858, 860–863, 865, 866, 869)
- **EOL detection & conversion** (Windows CRLF / Unix LF / Macintosh CR)
- **23 upstream themes** (Monokai, Solarized, Zenburn, Twilight, Obsidian, DarkModeDefault, …)
  plus all 93 lexer style definitions from `stylers.model.xml`

### Editing
- Undo/redo, cut/copy/paste, find & replace (match case, whole word, POSIX regex with `\1`
  back-references, dot-all, wrap-around, in-selection, count, mark all)
- **Find in Files** window with recursive search, filename filters, regex support and a
  results table (double-click to jump)
- Go to line, matching brace navigation, select matching braces
- **Bookmarks**: toggle/next/previous/clear, cut/copy/delete bookmarked lines, remove
  un-bookmarked lines, invert bookmarks
- **Macros**: recording, playback, repeat N times, save/load recorded macros
- **Multi-selection** (`Multi-select All/Next` with case/word variants) via Scintilla
- Line operations: duplicate, delete, join, split, move up/down, remove empty/duplicate lines,
  reverse/randomize order, 14 sort variants (lexicographic, locale, integer, decimal, length)
- Comment/uncomment (single-line, block, and non-toggling variants)
- Case conversion (UPPERCASE, lowercase, Proper, Sentence, iNVERT, ranDOm)
- Blank operations: trim trailing/leading/both, EOL to space, TAB↔Space conversions
- Column Editor, Insert Date/Time (short, long, custom), EOL conversion, RTL/LTR text direction
- Auto-completion from Notepad++ **API XML files** + document words; function parameter hints
- Smart highlighting of the selected token; find marks; token mark styles 1–5; folding controls
- **Mime Tools**: Base64, URL and Hex encode/decode; MD5, SHA-1, SHA-256, SHA-512
- **Run…** command with Notepad++ variables (`$(FULL_CURRENT_PATH)`, `$(CURRENT_DIRECTORY)`,
  `$(FILE_NAME)`, `$(NAME_PART)`, `$(EXT_PART)`, `$(CURRENT_WORD)`, `$(CURRENT_LINE)`,
  `$(CURRENT_COLUMN)`, `$(NPP_DIRECTORY)`)
- Monitoring (`tail -f`) mode for open files
- Preferences + Style Configurator, style theme import, plugin import

### Plugins
- Native macOS plugin SDK (`macos/sdk/NppMacPluginAPI.h`) with host callbacks for Scintilla
  messages, document text, selection, file paths, opening files and alerts
- Plugin host loads `.dylib` plugins from `Notepad++.app/Contents/PlugIns` and
  `~/Library/Application Support/Notepad++/plugins`
- Example plugin included: **Word Count** (`Word Count`, `Upper Case Selection`)
- See [docs/PLUGIN_SDK.md](docs/PLUGIN_SDK.md)

> **Windows `.dll` plugins** are PE binaries that call Win32 HWND/GDI APIs; they cannot be
> loaded natively in a macOS process. The SDK is the macOS equivalent — plugin source can be
> ported to it. Built-in Mime Tools and all other core features are native.

---

## Requirements

- macOS 14.0 or later
- Apple Silicon (arm64) by default (the build scripts accept `ARCH=x86_64` for an Intel build)
- Xcode / Command Line Tools (Clang with C++20, Swift 5.9+)
- No third-party runtime dependencies; Scintilla, Lexilla and all resources are vendored in this repo

## Build

```bash
git clone https://github.com/sag001_admin/notepad-plus-plus-macos.git
cd notepad-plus-plus-macos
./macos/build_app.sh          # or: make build
```

The build:
1. compiles Scintilla (Cocoa backend) and Lexilla into static libraries
   (`macos/build/lib/libscintilla.a`, `liblexilla.a`)
2. compiles the ObjC++ engine bridge and SwiftUI sources with `swiftc` (no Xcode project needed)
3. bundles resources (language/style models, themes, APIs, themes, icons, UDLs)
4. builds the example plugin and ad-hoc signs the bundle

Output: `macos/build/Notepad++.app`

### Create a DMG installer

```bash
make dmg            # builds app + macos/build/Notepad++-<version>-macos-<arch>.dmg (+ .sha256)
```

The DMG contains `Notepad++.app`, an `Applications` symlink, `Install Notepad++.command` and
`Install.txt`.

### Mac App Store build (optional)

A sandboxed Mac App Store variant can be built with `make mas` / `./macos/build_mas.sh`; see
[macos/MAS/README.md](macos/MAS/README.md) for required certificates, provisioning profile and
upload steps.

### Run

```bash
open macos/build/Notepad++.app
# open a file:
open -a "$PWD/macos/build/Notepad++.app" samples/notepad4ever.cpp
# or directly:
./macos/build/Notepad++.app/Contents/MacOS/Notepad++ samples/notepad4ever.cpp
```

### Self-test

```bash
./macos/build/Notepad++.app/Contents/MacOS/Notepad++ --self-test
```

The self-test exercises search/replace/regex, languages & lexers, comment/case/whitespace/line
commands, encodings & save/load round trips, bookmarks, macros, MIME tools, Find-in-Files,
plugin host API, themes/preferences, menus/toolbar assets, language detection, every
language-extension mapping, menu command dispatch and more. Expected last line:
`SELF-TEST FAILURES: 0`.

### Clean

```bash
make clean     # removes macos/build
```

---

## Repository layout

```
.
├── macos/                        # macOS port (this project's code)
│   ├── swiftui/                  # SwiftUI app: views, model, commands, sheets, engines
│   │   ├── NotepadApp.swift      # @main App, scenes, AppDelegate
│   │   ├── AppModel.swift        # ObservableObject state + document/status/tabs
│   │   ├── AppModel+*.swift      # documents, commands, editing, search, tools, actions
│   │   ├── Views.swift           # main layout, menu bar, toolbar, tabs, status bar, panels
│   │   ├── Theme.swift           # palette from NppDarkMode.cpp + stylers theme colours
│   │   ├── MenuSpec.swift        # generated from Notepad_plus.rc
│   │   ├── ToolbarSpec.swift     # generated from Notepad_plus.cpp toolBarIcons[]
│   │   ├── SearchEngine.swift    # Scintilla search/replace helpers
│   │   ├── FindInFilesEngine.swift
│   │   ├── FindReplaceView.swift / FindInFilesView.swift / PreferencesView.swift
│   │   ├── Panels.swift          # Character panel, clipboard history, windows, shortcuts
│   │   ├── Plugins.swift         # native dylib plugin host (C host API table)
│   │   ├── SciSupport.swift      # Scintilla message helpers, status model, paths
│   │   └── SelfTest.swift        # --self-test harness
│   ├── src/                      # ObjC++ engine bridge (exposed to Swift via bridging header)
│   │   ├── NppConfig.{h,mm}      # XML models, themes, styles, encodings, APIs, detection
│   │   ├── NppEditor.{h,mm}      # Scintilla Cocoa wrapper (margins, folding, bookmarks…)
│   │   ├── NppDocument.{h,mm}    # file load/save, encoding/EOL detection, dirty state
│   │   ├── NppSciConstants.h     # generated numeric Scintilla/Lexilla constants for Swift
│   │   └── NppLangTable.h        # generated language→lexer table
│   ├── sdk/NppMacPluginAPI.h     # plugin SDK header
│   ├── plugins-src/WordCountPlugin.c
│   ├── compat/windows.h          # tiny shim so LexUser.cxx compiles on Clang
│   ├── tools/gen_ui_assets.py    # regenerates icons, MenuSpec/ToolbarSpec
│   ├── Resources/
│   │   ├── AppIcon.icns          # Mac Editor Icons app icon
│   │   ├── DocumentIcons/*.icns  # per-file-type document icons
│   │   └── Icons/                # upstream toolbar/tab icons + Template/ (Mac Editor Icons)
│   └── build_*.sh, build_dmg.sh  # build & DMG packaging pipeline
├── scintilla/                    # vendored upstream Scintilla (Cocoa backend) — GPLv3
├── lexilla/                      # vendored upstream Lexilla lexers — GPLv3
├── PowerEditor/                  # selected upstream Notepad++ resources:
│   ├── src/langs.model.xml       # 96 language definitions + keywords/extensions
│   ├── src/stylers.model.xml     # 93 lexer style definitions
│   ├── src/Notepad_plus.rc / .cpp / icons/  # source of the UI replica (menus, toolbar, icons)
│   ├── installer/themes/         # 23 themes
│   ├── installer/APIs/           # autocompletion API files
│   ├── installer/functionList/   # function list definitions
│   └── bin/userDefineLangs/      # preinstalled UDL definitions
├── samples/notepad4ever.cpp
├── docs/PLUGIN_SDK.md, screenshot.png
├── ARCHITECTURE.md
├── CONTRIBUTING.md
├── NOTICE.md
├── LICENSE                       # GNU GPL v3 (upstream Notepad++ license)
├── Makefile
└── .github/workflows/build.yml   # CI: build + self-test + artifact
```

## Architecture

See [ARCHITECTURE.md](ARCHITECTURE.md) for the full layered design, data flow and build pipeline.

Short version:

```
SwiftUI Views / Commands / Sheets
            │  @EnvironmentObject
            ▼
AppModel (+ extensions)  ──  SearchEngine, FindInFilesEngine, Plugins
            │  ObjC++ bridge (bridging header)
            ▼
NppConfig / NppEditor / NppDocument (ObjC++)
            │  Scintilla messages
            ▼
Scintilla (Cocoa) + Lexilla static libraries
```

## Supported formats

- Languages: every language in upstream `langs.model.xml` (96 entries, absolute extension
  coverage of all 245 extensions) plus built-in Markdown.
- Encodings: 50+ listed in **Encoding** menu (Unicode, ISO-8859 family, Windows codepages,
  OEM codepages, CJK, Cyrillic, Thai, Macintosh).
- Themes: all upstream theme XML files plus custom themes in
  `~/Library/Application Support/Notepad++/themes`.

## Limitations / roadmap

- macOS UI is SwiftUI; a few Windows-only features are present in the menu for fidelity but
  show an informational message: split view, Project Panels, Change History navigation,
  Paste HTML/RTF, Windows shell integration.
- Only arm64 binaries are built by default; set `ARCH=x86_64` for Intel (or build universal by
  adapting `build_libs.sh` / `build_swiftui_app.sh`).
- The bundle is ad-hoc signed for local use; distribution requires a Developer ID certificate
  and notarization.
- Native macOS plugins use the provided SDK; Windows DLL plugins require porting.

## Credits & license

Notepad++ is © Don HO and contributors, licensed under **GNU GPL v3**.
Scintilla and Lexilla are © Neil Hodgson and contributors, licensed under a permissive
license compatible with GPLv3 (see upstream `scintilla/License.txt`, `lexilla/License.txt`).
App, document and template toolbar icons come from the **Mac Editor Icons** pack.

This macOS port keeps upstream license notices and is distributed under **GNU GPL v3**.
See [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md).
