/*
 * Notepad++ for macOS - native plugin SDK
 *
 * Notepad++ plugins on Windows are PE DLLs built against the Win32 HWND API and
 * cannot be loaded into a macOS process. This SDK provides the same concepts
 * (NppData, menu commands, SendMessage-style Scintilla calls) as a native
 * macOS dylib interface.
 *
 * A plugin is a .dylib placed in one of:
 *   - Notepad++.app/Contents/PlugIns/
 *   - ~/Library/Application Support/Notepad++/plugins/
 *
 * Required export:
 *   const NppMacPluginInfo *nppGetPluginInfo(void);
 * Optional exports:
 *   void nppSetData(NppMacData data);
 *   void nppCleanUp(void);
 */
#ifndef NPP_MAC_PLUGIN_API_H
#define NPP_MAC_PLUGIN_API_H

#include <stdint.h>

#define NPP_MAC_PLUGIN_API_VERSION 1

#ifdef __cplusplus
extern "C" {
#endif

typedef struct NppMacData NppMacData;

typedef struct {
    int version;
    /* Send a Scintilla message (SCI_*) to the current editor. Returns the Scintilla result. */
    intptr_t (*sendScintilla)(void *scintillaHandle, unsigned int message, uintptr_t wParam, intptr_t lParam);
    /* Copies the current document text as UTF-8. Returns required size including NUL. */
    int (*getCurrentText)(void *nppHandle, char *out, int outSize);
    /* Replaces the current document text with UTF-8 text. */
    void (*setCurrentText)(void *nppHandle, const char *utf8);
    /* Copies the full path of the current file. Returns required size including NUL. */
    int (*getCurrentFilePath)(void *nppHandle, char *out, int outSize);
    /* Copies the file name (or "new N") of the current document. Returns required size including NUL. */
    int (*getCurrentFileName)(void *nppHandle, char *out, int outSize);
    /* Copies the directory of the current file (or home directory). Returns required size including NUL. */
    int (*getCurrentDirectory)(void *nppHandle, char *out, int outSize);
    /* Copies the current selection as UTF-8. Returns required size including NUL. */
    int (*getSelectionText)(void *nppHandle, char *out, int outSize);
    /* Replaces the current selection (or inserts at the caret if empty) with UTF-8 text. */
    void (*replaceSelection)(void *nppHandle, const char *utf8);
    /* Shows a native alert. */
    void (*showMessage)(void *nppHandle, const char *title, const char *message);
    /* Opens a file in a new tab (or activates it if already open). Returns 1 on success. */
    int (*openFile)(void *nppHandle, const char *path);
    /* Version string of the host application. */
    const char *(*getHostVersion)(void);
} NppMacHostAPI;

struct NppMacData {
    void *nppHandle;              /* opaque host handle */
    void *scintillaMainHandle;    /* opaque handle for sendScintilla */
    void *scintillaSecondHandle;  /* unused, always NULL */
    const NppMacHostAPI *host;    /* host helper functions */
};

typedef void (*NppMacFunc)(void);

typedef struct {
    const char *itemName;   /* UTF-8 menu item title */
    NppMacFunc pFunc;       /* called on the main thread when the item is chosen */
    const char *shortcut;   /* optional, e.g. "cmd+shift+w", "ctrl+alt+f"; NULL for none */
    int toggle;             /* reserved for future use, set to 0 */
} NppMacFuncItem;

typedef struct {
    int size;               /* sizeof(NppMacPluginInfo) */
    const char *moduleName; /* plugin name shown in the Plugins menu */
    NppMacFuncItem *funcs;
    int funcCount;
} NppMacPluginInfo;

#ifdef __cplusplus
}
#endif

#endif /* NPP_MAC_PLUGIN_API_H */
