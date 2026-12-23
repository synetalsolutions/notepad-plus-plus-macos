// macOS shim: Notepad++'s LexUser.cxx includes <windows.h> but is otherwise portable.
#pragma once
#include <cstdio>
#include <cstdlib>
static inline char *_itoa(int value, char *str, int base) {
    if (base == 10) { std::snprintf(str, 32, "%d", value); return str; }
    std::snprintf(str, 32, "%x", value); return str;
}
static inline char *_ultoa(unsigned long value, char *str, int base) {
    if (base == 10) { std::snprintf(str, 32, "%lu", value); return str; }
    std::snprintf(str, 32, "%lx", value); return str;
}
