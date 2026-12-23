/*
 * Example native macOS plugin for Notepad++ (built as WordCountPlugin.dylib).
 * Demonstrates the NppMacPluginAPI: menu commands, host text access and Scintilla messages.
 */
#include "NppMacPluginAPI.h"
#include <stdlib.h>
#include <string.h>
#include <stdio.h>

static NppMacData gData;

static void countWordsCommand(void) {
    if (!gData.host) return;
    int needed = gData.host->getCurrentText(gData.nppHandle, NULL, 0);
    if (needed <= 1) {
        gData.host->showMessage(gData.nppHandle, "Word Count", "The document is empty.");
        return;
    }
    char *buffer = (char *)malloc((size_t)needed + 1);
    if (!buffer) return;
    gData.host->getCurrentText(gData.nppHandle, buffer, needed);
    long words = 0, lines = 1, chars = 0;
    int inWord = 0;
    for (char *p = buffer; *p; p++) {
        unsigned char c = (unsigned char)*p;
        chars++;
        if (c == '\n') lines++;
        if (c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '\f' || c == '\v') {
            inWord = 0;
        } else if (!inWord) {
            inWord = 1;
            words++;
        }
    }
    free(buffer);
    char message[256];
    snprintf(message, sizeof(message), "Words: %ld\nLines: %ld\nCharacters (bytes): %ld", words, lines, chars);
    gData.host->showMessage(gData.nppHandle, "Word Count", message);
}

static void upperSelectionCommand(void) {
    if (!gData.host) return;
    int needed = gData.host->getSelectionText(gData.nppHandle, NULL, 0);
    if (needed <= 1) {
        gData.host->showMessage(gData.nppHandle, "Upper Case Selection", "Select some text first.");
        return;
    }
    char *buffer = (char *)malloc((size_t)needed + 1);
    if (!buffer) return;
    gData.host->getSelectionText(gData.nppHandle, buffer, needed);
    for (char *p = buffer; *p; p++) {
        if (*p >= 'a' && *p <= 'z') *p = (char)(*p - 'a' + 'A');
    }
    gData.host->replaceSelection(gData.nppHandle, buffer);
    free(buffer);
}

static void initData(NppMacData data) {
    gData = data;
}

static NppMacFuncItem gFuncs[] = {
    { "Word Count", countWordsCommand, NULL, 0 },
    { "Upper Case Selection", upperSelectionCommand, NULL, 0 },
};

static NppMacPluginInfo gInfo = {
    sizeof(NppMacPluginInfo),
    "Word Count",
    gFuncs,
    2,
};

const NppMacPluginInfo *nppGetPluginInfo(void) {
    return &gInfo;
}

void nppSetData(NppMacData data) {
    initData(data);
}
