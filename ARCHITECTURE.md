# Architecture

Notepad++ for macOS is a layered application. The UI and application logic are written in
Swift/SwiftUI; the editor engine is the original C++ Scintilla/Lexilla code compiled for macOS.
A thin Objective-C++ bridge exposes the engine to Swift.

```
┌────────────────────────────────────────────────────────────────────────────┐
│  Presentation (SwiftUI)                                                    │
│  NotepadApp · MainView · InWindowMenuBarView · ToolbarView · TabStripView  │
│  StatusBarView · SidePanelView · FindReplaceView · FindInFilesView ·       │
│  PreferencesView · Panels (Character / Clipboard / Windows / Shortcuts)    │
└───────────────────────────────────┬────────────────────────────────────────┘
                                    │ @EnvironmentObject / @Published
┌───────────────────────────────────▼────────────────────────────────────────┐
│  Application state & controllers                                           │
│  AppModel (ObservableObject)                                               │
│   ├─ AppModel+Documents / DocumentsClose   file open/save/close/session    │
│   ├─ AppModel+Commands                    menu command dispatcher          │
│   ├─ AppModel+CommandsActions             command implementations          │
│   ├─ AppModel+Edit / CommentCase / LineTransforms / Mime / ViewTools       │
│   ├─ AppModel+Search                      find/replace navigation          │
│   ├─ SearchEngine (Scintilla target API)  FindInFilesEngine                │
│   ├─ Plugins (dlopen/dlsym host)          Theme (palette)                  │
│   └─ MenuSpec / ToolbarSpec               generated UI definitions          │
└───────────────────────────────────┬────────────────────────────────────────┘
                                    │ bridging header (`swiftui/NotepadBridge.h`)
┌───────────────────────────────────▼────────────────────────────────────────┐
│  Engine bridge (Objective-C++)                                             │
│  NppConfig   XML models, themes, styles, encodings, APIs, UDL, detection   │
│  NppEditor   ScintillaView wrapper: margins, folding, bookmarks, search,   │
│              smart highlight, autocomplete, macro record/playback          │
│  NppDocument file I/O, encoding/EOL detection, dirty/savepoint state       │
│  NppSciConstants.h / NppLangTable.h  generated Swift-visible tables         │
└───────────────────────────────────┬────────────────────────────────────────┘
                                    │ Scintilla messages (SCI_*) + Lexilla API
┌───────────────────────────────────▼────────────────────────────────────────┐
│  Native engines (vendored upstream, unmodified)                            │
│  Scintilla C++ core + Cocoa backend  |  Lexilla (142 lexers)               │
│  built into macos/build/lib/libscintilla.a and liblexilla.a                │
└────────────────────────────────────────────────────────────────────────────┘
```

## Why this split?

- **Scintilla's Cocoa front-end (`ScintillaView`) is Objective-C++** and exposes a
  message-based API (`SCI_*`). Swift cannot include its C++ headers directly, so
  `NppEditor`/`NppConfig`/`NppDocument` wrap all C++ interop and expose a pure Objective-C
  surface to Swift.
- **SwiftUI is the UI technology** (as requested): `App`/`Scene`/`Commands`, `ObservableObject`,
  `@Published`, sheets, `NSViewRepresentable` only for embedding the Scintilla editor view.
- **UI fidelity is generated, not hand-copied.** Menu titles and structure come from
  `PowerEditor/src/Notepad_plus.rc`, toolbar order and icon names from
  `PowerEditor/src/Notepad_plus.cpp` (`toolBarIcons[]`) and `Notepad_plus.rc` icon resources,
  colors from `NppDarkMode.cpp` and theme XML. `macos/tools/gen_ui_assets.py` parses these
  upstream files and emits `MenuSpec.swift`, `ToolbarSpec.swift`, toolbar/tab icons and the app
  icon. Re-running it after updating the vendored upstream files keeps the replica in sync.

## Engine bridge

### `NppConfig` (`macos/src/NppConfig.{h,mm}`)
- Parses `langs.model.xml` into `NppLanguage` objects (display names, extensions, comments,
  keyword lists by class index) and merges them with the language→Lexilla lexer table
  (`NppLangTable.h`, generated from `ScintillaEditView.cpp`).
- Parses `stylers.model.xml` and theme XMLs into `NppStyle` / `NppLexerStyles`; computes merged
  effective global widget styles (theme overriding the default model).
- `applyLanguage:toView:` installs the Lexilla lexer (`SCI_SETILEXER`), applies styles, keywords,
  global widget styles (caret line, selection, line number/change-history/fold margins, fold
  markers, whitespace, indicators) and re-colourises the document.
- Owns encoding detection/decoding (`decodeData:`), encoding encoding (`encodeString:`) and the
  canonical encoding list used by the Encoding menu.
- Provides API-file entries for autocompletion, preinstalled UDL metadata, and preferences
  (backed by `NSUserDefaults`).

### `NppEditor` (`macos/src/NppEditor.{h,mm}`)
- Owns a `ScintillaView`, registers as its notification delegate, exposes Swift-friendly
  `msg:wParam:lParam:` plus helpers (`text`, `setText:`, `goToLine:column:`, bookmarks, macros).
- Margin layout mirrors Notepad++: 0 line numbers, 1 bookmark (16 px), 2 change history (9 px),
  3 fold (14 px); fold margin click toggles fold, bookmark margin click toggles bookmark.
- Handles smart highlighting (indicator 29) and autocompletion list building from API entries +
  language keywords + local identifiers, shown via `SCI_AUTOCSHOW`.
- Macro recording captures `SCN_MACRORECORD` actions, copies transient text pointers into
  strings for safe playback, and supports saving/loading as JSON.

### `NppDocument` (`macos/src/NppDocument.{h,mm}`)
- Loads a file, detects encoding and EOL, detects language by filename/extensions and falls back
  to content detection (shebang / first-line patterns matching `Buffer.cpp`), manages modified
  state, read-only flag, save with optional backup, and serialization to `currentData`.

## Data flow examples

**Open file**
1. `AppModel.open(url:)` → `NppDocument.loadPath(path)`
2. `NppDocument` reads bytes → `NppConfig.decodeData:` (BOM / UTF-8 / UTF-16 / ANSI fallback)
3. EOL counting → `SC_EOL_*`; `NppEditor.setText:`
4. `NppConfig.languageForFileName:` → lexical fallback → `applyLanguage:toView:`
5. `AppModel.refreshStatus()` updates tab titles, status bar, window title.

**Menu command**
1. SwiftUI `Menu` renders nodes from `AppMenuSpec.root` (generated from `Notepad_plus.rc`)
2. Selecting an item calls `AppModel.perform(commandID)` (or `setEncoding` / `selectLanguage`)
3. Command dispatch in `AppModel+Commands.swift` maps `IDM_*` IDs to editor operations;
   specialised implementations live in `AppModel+CommandsActions.swift` and the other
   `AppModel+*.swift` extensions.

**Search**
1. `FindReplaceView` edits `AppModel.findState` (`FindState` with flags for case/word/regex/POSIX)
2. `SearchEngine` drives Scintilla target search (`SCI_SETTARGETSTART/END`, `SCI_SEARCHINTARGET`,
   `SCI_REPLACETARGET[RE]`) with wrap-around and selection support
3. `FindInFilesEngine` performs recursive file-system search for the Find in Files sheet

## Plugin host

`Plugins.swift` loads `.dylib` files from the app's `Contents/PlugIns` and the user Application
Support directory via `dlopen`, resolves `nppGetPluginInfo` / `nppSetData` / `nppCleanUp`, and
publishes menu commands under **Plugins**. Host functions are C function pointers that bridge
back to `AppModel`/`NppEditor` (see `macos/sdk/NppMacPluginAPI.h` and `docs/PLUGIN_SDK.md`).

## Build pipeline

```
macos/build_libs.sh
  ├─ clang++ (C++20, ObjC++ ARC) → Scintilla core + cocoa/*.mm → libscintilla.a
  └─ clang++ Lexilla src + lexlib + lexers (+ compat/windows.h shim) → liblexilla.a

macos/build_swiftui_app.sh
  ├─ (if missing) python3 tools/gen_ui_assets.py → icons + MenuSpec/ToolbarSpec
  ├─ clang++ ObjC++ bridge (NppConfig/NppEditor/NppDocument) → obj
  ├─ swiftc SwiftUI sources + bridge header + object files + static libs → Notepad++ binary
  ├─ copy resources: langs/stylers models, themes, APIs, functionList, UDLs, Icons, AppIcon
  ├─ build WordCountPlugin.dylib
  └─ codesign (ad-hoc)
```

`macos/build_app.sh` is the single entry point (delegates to `build_swiftui_app.sh`).
`build_libs.sh` is incremental (skips object files newer than sources) and takes `ARCH`.

## Testing

`macos/swiftui/SelfTest.swift` is compiled into the app and runs with `--self-test` after
launch. It covers ~100 assertions across search/replace/regex, language/lexer switching,
comments, case conversion, trimming/sorting/line operations, EOL + encoding round-trips,
bookmarks, macros, MIME transforms, Find-in-Files, plugin loading + host API, themes,
preferences, tabs, recent files, API data, all languages having a Lexilla lexer, all
extensions mapping to their language, content/special-name detection, Markdown highlighting,
menu/format command IDs, menu tree size, toolbar icon presence, and command dispatcher
behaviour. CI (`.github/workflows/build.yml`) builds the app and asserts
`SELF-TEST FAILURES: 0`.

## Design decisions & trade-offs

- **Vendored upstream subset**: Scintilla, Lexilla and only the Notepad++ resource files needed
  to build and generate the replica are vendored (see `NOTICE.md`). This keeps the repository
  self-contained and reproducible without fetching upstream during builds.
- **No modifications to Scintilla/Lexilla sources**: the only compatibility helper is
  `macos/compat/windows.h` (used solely while compiling `LexUser.cxx`), keeping upstream
  attribution and updates simple.
- **Generated constants**: `NppSciConstants.h` is generated from Scintilla/`SciLexer.h` so Swift
  can reference numeric `SCI_*`/`SCN_*`/`SCE_*` constants without importing C++ headers.
- **Native title bar**: macOS's native title bar is used with the title updated to Notepad++'s
  format; the custom hidden-title-bar approach did not render reliably across macOS SDK versions.
- **Windows-only features**: items exist in the generated menu for fidelity; ones that rely on
  Win32 integration announce that they are unavailable rather than silently failing.
