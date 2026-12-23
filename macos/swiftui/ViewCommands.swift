import SwiftUI

/// View, Encoding, Language and Settings menus.
struct ViewCommands: Commands {
    @ObservedObject var model: AppModel

    var body: some Commands {
        CommandMenu("View") {
            Button("Always on Top") { model.toggleAlwaysOnTopAction() }
            Button("Word Wrap") { model.toggleWordWrapAction() }
            Divider()
            Button("Show Line Numbers") { model.toggleLineNumbersAction() }
            Button("Show Symbol Margin (folding)") { model.toggleSymbolMarginAction() }
            Button("Show Whitespace and TAB") { model.toggleWhitespaceAction() }
            Button("Show End of Line") { model.toggleEOLAction() }
            Button("Show All Characters") { model.toggleShowAllCharsAction() }
            Divider()
            Button("Zoom In") { model.zoomInAction() }
                .keyboardShortcut("=", modifiers: .command)
            Button("Zoom Out") { model.zoomOutAction() }
                .keyboardShortcut("-", modifiers: .command)
            Button("Restore Default Zoom") { model.zoomResetAction() }
                .keyboardShortcut("0", modifiers: .command)
            Divider()
            Button("Toggle Full Screen") { model.toggleFullScreenAction() }
                .keyboardShortcut("f", modifiers: [.command, .control])
            Button("Auto-Completion") { model.showAutocompleteAction() }
                .keyboardShortcut(.space, modifiers: .control)
        }

        CommandMenu("Encoding") {
            ForEach(model.encodingNames, id: \.self) { enc in
                Button {
                    model.setEncoding(enc)
                } label: {
                    if model.currentEncoding == enc {
                        Label(enc, systemImage: "checkmark")
                    } else {
                        Text(enc)
                    }
                }
            }
        }

        CommandMenu("Language") {
            Button {
                model.selectLanguage(named: "normal")
            } label: {
                if model.currentLanguageName == "normal" {
                    Label("Normal text", systemImage: "checkmark")
                } else {
                    Text("Normal text")
                }
            }
            Divider()
            ForEach(model.sortedLanguages, id: \.name) { lang in
                Button {
                    model.selectLanguage(named: lang.name)
                } label: {
                    if model.currentLanguageName == lang.name {
                        Label(lang.displayName, systemImage: "checkmark")
                    } else {
                        Text(lang.displayName)
                    }
                }
            }
        }

        CommandMenu("Settings") {
            Button("Preferences...") { model.openPreferences(section: 0) }
                .keyboardShortcut(",", modifiers: .command)
            Button("Style Configurator...") { model.openStyleConfigurator() }
        }
    }
}
