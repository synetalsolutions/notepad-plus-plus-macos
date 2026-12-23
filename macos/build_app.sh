#!/usr/bin/env bash
# Primary build entry point: builds the SwiftUI Notepad++ app.
set -e
"$(cd "$(dirname "$0")" && pwd)/build_swiftui_app.sh" "$@"
