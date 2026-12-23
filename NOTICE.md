# Notices & Attribution

This repository contains a macOS port ("Notepad++ for macOS") plus vendored upstream source and
resources. All upstream copyrights and licenses are retained.

## Upstream components

### Notepad++
- Project: https://github.com/notepad-plus-plus/notepad-plus-plus
- Copyright © Don HO and Notepad++ contributors
- License: GNU General Public License v3 (`LICENSE`)
- Vendored files: `PowerEditor/src/langs.model.xml`, `PowerEditor/src/stylers.model.xml`,
  `PowerEditor/src/Notepad_plus.rc`, `PowerEditor/src/Notepad_plus.cpp`,
  `PowerEditor/src/toolbarButtonsConf_example.xml`, `PowerEditor/src/resource.h`,
  `PowerEditor/src/icons/**`, `PowerEditor/installer/themes/**`,
  `PowerEditor/installer/APIs/**`, `PowerEditor/installer/functionList/**`,
  `PowerEditor/bin/userDefineLangs/**`.
- These files are used as data/source for language definitions, styling, themes, menus,
  toolbar icons and UI replica generation. They are unmodified.

### Scintilla
- Project: https://www.scintilla.org/
- Copyright © Neil Hodgson and contributors
- License: Historical Permission Notice and Disclaimer (see `scintilla/License.txt`)
- Vendored directory: `scintilla/` (unmodified)

### Lexilla
- Project: https://www.scintilla.org/Lexilla.html
- Copyright © Neil Hodgson and contributors
- License: Historical Permission Notice and Disclaimer (see `lexilla/License.txt`)
- Vendored directory: `lexilla/` (unmodified)

### Mac Editor Icons (icon pack)
- Contents used: App icon (`1 App Icon/AppIcon.icns`), document icons
  (`2 Document Icons/icns/*.icns`), and template toolbar icons
  (`3 Toolbar Icons/png-template/*.png`) supplied as `Mac-Editor-Icons.zip`.
- Stored in `macos/Resources/AppIcon.icns`, `macos/Resources/DocumentIcons/` and
  `macos/Resources/Icons/Template/`.

## macOS port

The contents of `macos/`, `docs/`, `samples/`, root build/docs files and repository metadata are
the macOS port implementation. It is distributed under the GNU General Public License v3 to be
compatible with the combined work.

## Generator / build scripts

`macos/tools/gen_ui_assets.py` reads the upstream Notepad++ resource files to generate:

- `macos/swiftui/MenuSpec.swift` (from `PowerEditor/src/Notepad_plus.rc`)
- `macos/swiftui/ToolbarSpec.swift` (from `PowerEditor/src/Notepad_plus.cpp toolBarIcons[]`)
- toolbar/tabbar/chameleon PNG icons and the app `.icns` (from `PowerEditor/src/icons/**`)

Generated files and icons are checked in so that building the app requires no Python packages.
Re-run the generator if you update the vendored upstream resources:

```bash
python3 macos/tools/gen_ui_assets.py   # requires Pillow (PIL)
```
