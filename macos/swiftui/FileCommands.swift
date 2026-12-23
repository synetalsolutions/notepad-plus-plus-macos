import SwiftUI

/// App menu and File menu commands.
struct FileCommands: Commands {
    @ObservedObject var model: AppModel

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About \(model.appDisplayName)") { model.showAboutAction() }
        }
        CommandGroup(replacing: .appSettings) {
            Button("Preferences...") { model.openPreferences(section: 0) }
        }
        CommandGroup(replacing: .newItem) {
            Button("New") { model.newDocument() }
                .keyboardShortcut("n", modifiers: .command)
            Button("Open...") { model.openPanel() }
                .keyboardShortcut("o", modifiers: .command)
            Button("Open Containing Folder in Finder") { model.revealCurrentInFinder() }
                .keyboardShortcut("o", modifiers: [.command, .option])
            Button("Reload from Disk") { model.reloadCurrentFromDisk() }
                .keyboardShortcut("r", modifiers: [.command, .option])
            Divider()
            Button("Save") { model.saveCurrent() }
                .keyboardShortcut("s", modifiers: .command)
            Button("Save As...") { model.saveAsCurrent() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            Button("Save a Copy As...") { model.saveCopyAsCurrent() }
                .keyboardShortcut("s", modifiers: [.command, .option, .shift])
            Button("Save All") { model.saveAll() }
                .keyboardShortcut("s", modifiers: [.command, .option])
            Button("Rename...") { model.renameCurrentFile() }
            Divider()
            Button("Close") { model.closeCurrentDocument() }
                .keyboardShortcut("w", modifiers: .command)
            Button("Close All") { model.closeAllDocuments() }
                .keyboardShortcut("w", modifiers: [.command, .shift])
            Button("Move to Trash") { model.moveCurrentToTrash() }
            Divider()
            Menu("Open Recent") {
                ForEach(model.recentFiles, id: \.self) { path in
                    Button(displayPath(path)) { model.openRecent(path) }
                }
                if !model.recentFiles.isEmpty {
                    Divider()
                    Button("Clear Recent Files") { model.clearRecentFiles() }
                }
            }
        }
    }

    private func displayPath(_ path: String) -> String {
        let home = NSHomeDirectory()
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}
