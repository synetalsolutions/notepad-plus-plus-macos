# Native macOS Plugin SDK

Notepad++ for macOS loads native plugins as macOS dynamic libraries (`.dylib`). The SDK header is
`macos/sdk/NppMacPluginAPI.h`.

## Where plugins live

- `Notepad++.app/Contents/PlugIns/*.dylib` (bundled plugins)
- `~/Library/Application Support/Notepad++/plugins/*.dylib` (user plugins)

Plugins are discovered at launch, and reloaded after **Settings > Import > Import plugin(s)...**.

## Minimal plugin

```c
#include "NppMacPluginAPI.h"
#include <stdio.h>
#include <stdlib.h>

static NppMacData gData;

static void hello(void) {
    gData.host->showMessage(gData.nppHandle, "Hello", "Plugin command executed!");
}

static void upperSelection(void) {
    int needed = gData.host->getSelectionText(gData.nppHandle, NULL, 0);
    if (needed <= 1) return;
    char *buf = malloc((size_t)needed);
    gData.host->getSelectionText(gData.nppHandle, buf, needed);
    for (char *p = buf; *p; ++p)
        if (*p >= 'a' && *p <= 'z') *p = (char)(*p - 'a' + 'A');
    gData.host->replaceSelection(gData.nppHandle, buf);
    free(buf);
}

static NppMacFuncItem gFuncs[] = {
    { "Say Hello", hello, NULL, 0 },
    { "Uppercase Selection", upperSelection, "cmd+shift+u", 0 },
};

static NppMacPluginInfo gInfo = {
    sizeof(NppMacPluginInfo), "My Plugin", gFuncs, 2
};

const NppMacPluginInfo *nppGetPluginInfo(void) { return &gInfo; }
void nppSetData(NppMacData data) { gData = data; }
```

Build:

```bash
clang -dynamiclib -O2 -I macos/sdk \
  -o MyPlugin.dylib my_plugin.c
cp MyPlugin.dylib macos/build/Notepad++.app/Contents/PlugIns/
```

## Exports

| Symbol | Required | Purpose |
|---|---|---|
| `const NppMacPluginInfo *nppGetPluginInfo(void)` | yes | Return name, command list |
| `void nppSetData(NppMacData data)` | no | Receive host handle + API table on load |
| `void nppCleanUp(void)` | no | Called when the app terminates |

## Host API (`NppMacHostAPI`)

- `sendScintilla(handle, message, wParam, lParam)` — send any `SCI_*` message to the current editor
- `getCurrentText`, `setCurrentText` — read/replace the whole document (UTF-8)
- `getCurrentFilePath`, `getCurrentFileName`, `getCurrentDirectory`
- `getSelectionText`, `replaceSelection` — selection as UTF-8 (replaces selection or inserts at caret)
- `openFile(path)` — open/activate a file in the app
- `showMessage(title, message)` — native alert
- `getHostVersion()` — host version string

Buffer-returning functions: call with `(NULL, 0)` to get the required size (including NUL), then
call again with an allocated buffer. `replaceSelection` / `setCurrentText` expect NUL-terminated
UTF-8.

`NppMacFuncItem.shortcut` accepts strings such as `"cmd+shift+w"`, `"ctrl+alt+f"`; pass `NULL`
for no shortcut.

## Windows plugins

Classic Notepad++ plugins are Windows PE DLLs that use `HWND`, `NPPM_*` messages and Win32
editing APIs. macOS cannot load PE binaries in-process. Porting a plugin to macOS means
implementing the same logic against `NppMacPluginAPI` (and, where needed, calling Scintilla
through `sendScintilla`).
