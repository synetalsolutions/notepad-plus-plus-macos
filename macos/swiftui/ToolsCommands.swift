import SwiftUI

/// Tools, Macro, Plugins, Window and Help menu commands.
struct ToolsCommands: Commands {
    @ObservedObject var model: AppModel

    private func functionKey(_ code: Int) -> KeyEquivalent {
        let scalar = UnicodeScalar(code) ?? UnicodeScalar(0x71)!
        return KeyEquivalent(Character(scalar))
    }

    var body: some Commands {
        CommandMenu("Tools") {
            Menu("Mime Tools") {
                Button("Base64 Encode") { model.mimeBase64EncodeAction() }
                Button("Base64 Decode") { model.mimeBase64DecodeAction() }
                Divider()
                Button("URL Encode") { model.mimeURLEncodeAction() }
                Button("URL Decode") { model.mimeURLDecodeAction() }
                Divider()
                Button("Hex Encode") { model.mimeHexEncodeAction() }
                Button("Hex Decode") { model.mimeHexDecodeAction() }
                Divider()
                Button("MD5 Hash") { model.mimeMD5Action() }
                Button("SHA-1 Hash") { model.mimeSHA1Action() }
                Button("SHA-256 Hash") { model.mimeSHA256Action() }
            }
            Divider()
            Button("Run...") { model.runCommandAction() }
                .keyboardShortcut(functionKey(NSF5FunctionKey), modifiers: [])
        }

        CommandMenu("Macro") {
            Button("Start / Stop Recording") { model.toggleMacroRecordingAction() }
                .keyboardShortcut("r", modifiers: [.command, .shift])
            Button("Playback") { model.playMacroAction() }
                .keyboardShortcut("p", modifiers: [.command, .shift])
        }

        CommandMenu("Plugins") {
            ForEach(model.pluginGroups) { group in
                Menu(group.name) {
                    ForEach(group.commands) { command in
                        Button(command.title) { model.invokePluginCommand(command) }
                    }
                }
            }
            if !model.pluginGroups.isEmpty { Divider() }
            Button("Open Plugins Folder") { model.openPluginsFolderAction() }
            Button("About Plugin Support...") { model.pluginInfoAction() }
        }

        CommandGroup(after: .windowList) {
            Divider()
            Button("Next Document") { model.nextDocument() }
                .keyboardShortcut(KeyEquivalent("\t"), modifiers: .control)
            Button("Previous Document") { model.previousDocument() }
                .keyboardShortcut(KeyEquivalent("\t"), modifiers: [.control, .shift])
        }

        CommandGroup(replacing: .help) {
            Button("Notepad++ Home Page") { model.openHomePageAction() }
            Button("Project Page on GitHub") { model.openProjectPageAction() }
            Button("Online User Manual") { model.openUserManualAction() }
            Button("Report an Issue") { model.openIssueTrackerAction() }
        }
    }
}
