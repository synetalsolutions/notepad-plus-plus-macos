# Contributing

Thanks for helping improve Notepad++ for macOS!

## Development setup

Requirements: macOS 14+, Xcode / Command Line Tools (Clang + Swift), no extra packages needed
for a normal build.

```bash
git clone https://github.com/sag001_admin/notepad-plus-plus-macos.git
cd notepad-plus-plus-macos
make build          # builds Scintilla/Lexilla + Notepad++.app
make test           # builds and runs the built-in self-test (expects SELF-TEST FAILURES: 0)
```

`macos/tools/gen_ui_assets.py` needs Python 3 with Pillow only if you want to regenerate icons
and menu/toolbar specs from the vendored upstream files; the generated outputs are committed.

## Project rules

- Keep the vendored `scintilla/`, `lexilla/` and `PowerEditor/` files unmodified; macOS-specific
  code belongs in `macos/`. If upstream compatibility is needed, use a shim under `macos/compat/`.
- UI text, menu structure, toolbar order/icons and colors should follow the upstream Notepad++
  sources (`PowerEditor/src/Notepad_plus.rc`, `Notepad_plus.cpp`, `NppDarkMode.cpp`,
  `stylers.model.xml`, themes). Prefer generating data over hand-copying it.
- SwiftUI is the UI layer. Keep the ObjC++ bridge thin and expose plain Objective-C types to
  Swift; avoid C++ headers in `macos/swiftui/NotepadBridge.h` beyond what is already exported.
- Add or update self-test assertions in `macos/swiftui/SelfTest.swift` when adding behaviour.
- Imports belong at the top of the file; avoid inline imports.
- Use exhaustive switches with a `default`/`never` check where appropriate for enums.

## Commits & PRs

- Use Conventional Commits: `feat:`, `fix:`, `docs:`, `chore:`, `refactor:`, `test:`.
- Keep changes focused. Run `make test` before opening a PR.
- Describe user-visible behaviour changes, mention any Windows-only menu items that remain
  informational stubs, and include the self-test result in the PR description.
- For UI-related changes, attach a screenshot of the app window.

## Reporting issues

Include macOS version, architecture (arm64/x86_64), steps to reproduce, sample file (if file
format related), and the `--self-test` result if applicable.
