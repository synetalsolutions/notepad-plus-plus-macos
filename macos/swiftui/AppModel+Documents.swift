import SwiftUI
import AppKit

extension AppModel {

    // MARK: Open

    func openPanel() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.canCreateDirectories = false
        if panel.runModal() == .OK {
            for url in panel.urls {
                _ = open(url: url)
            }
        }
        refreshStatus()
    }

    @discardableResult
    func openPath(_ path: String) -> Bool {
        return open(url: URL(fileURLWithPath: path))
    }

    @discardableResult
    func open(url: URL) -> Bool {
        let path = url.path
        if let existing = documents.firstIndex(where: { $0.filePath == path }) {
            selectDocument(at: existing)
            return true
        }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir), !isDir.boolValue else {
            return false
        }
        // Reuse a pristine untitled document in the same way Notepad++ replaces "new 1".
        if documents.count == 1, let only = documents.first, only.isUntitled, !only.isModified, only.editor.textLength() == 0 {
            guard only.loadPath(path) else {
                presentError("Could not open \"\(url.lastPathComponent)\".", title: "Open failed")
                return false
            }
            cfg.addRecentFile(path)
            selectedIndex = 0
            refreshStatus()
            focusCurrentEditor()
            return true
        }
        let doc = NppDocument(untitledWith: nextUntitled)
        nextUntitled += 1
        guard doc.loadPath(path) else {
            presentError("Could not open \"\(url.lastPathComponent)\".", title: "Open failed")
            return false
        }
        cfg.addRecentFile(path)
        addDocument(doc, activate: true)
        return true
    }

    @discardableResult
    func open(path: String, line: Int) -> Bool {
        let ok = openPath(path)
        if ok && line > 0 {
            currentEditor?.go(toLine: line, column: 1)
            refreshStatus()
        }
        return ok
    }

    func openRecent(_ path: String) {
        guard FileManager.default.fileExists(atPath: path) else {
            var recent = cfg.recentFiles
            recent.removeAll { $0 == path }
            cfg.recentFiles = recent
            NSSound.beep()
            refreshStatus()
            return
        }
        _ = openPath(path)
    }

    func clearRecentFiles() {
        cfg.recentFiles = []
    }

    // MARK: Save

    @discardableResult
    func saveDocumentSynchronously(_ doc: NppDocument) -> Bool {
        if doc.isUntitled || (doc.filePath ?? "").isEmpty {
            return saveAsPanel(for: doc)
        }
        let path = doc.filePath!
        if doc.savePath(path) {
            cfg.addRecentFile(path)
            refreshStatus()
            return true
        }
        presentError("Could not save \"\(doc.displayTitle())\".", title: "Save failed")
        return false
    }

    @discardableResult
    func saveDocument(_ doc: NppDocument, to url: URL) -> Bool {
        if cfg.backupOnSave, let oldPath = doc.filePath, FileManager.default.fileExists(atPath: oldPath) {
            let backup = AppPaths.backupDirectory.appendingPathComponent(url.lastPathComponent + ".bak")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.copyItem(at: URL(fileURLWithPath: oldPath), to: backup)
        }
        guard doc.savePath(url.path) else {
            presentError("Could not save \"\(url.lastPathComponent)\".", title: "Save failed")
            return false
        }
        cfg.addRecentFile(url.path)
        refreshStatus()
        return true
    }

    @discardableResult
    func saveAsPanel(for doc: NppDocument) -> Bool {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = doc.displayTitle()
        panel.canCreateDirectories = true
        if let path = doc.filePath, !path.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: path).deletingLastPathComponent()
        }
        if panel.runModal() == .OK, let url = panel.url {
            return saveDocument(doc, to: url)
        }
        return false
    }

    func saveCurrent() {
        guard let doc = currentDocument else { return }
        if doc.readOnly && !(doc.filePath ?? "").isEmpty {
            _ = saveAsPanel(for: doc)
            return
        }
        if doc.isUntitled || (doc.filePath ?? "").isEmpty {
            _ = saveAsPanel(for: doc)
            return
        }
        _ = saveDocumentSynchronously(doc)
    }

    func saveAsCurrent() {
        guard let doc = currentDocument else { return }
        _ = saveAsPanel(for: doc)
    }

    func saveCopyAsCurrent() {
        guard let doc = currentDocument else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = doc.displayTitle()
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try doc.currentData().write(to: url, options: .atomic)
            } catch {
                presentError("Could not save a copy: \(error.localizedDescription)", title: "Save a Copy failed")
            }
        }
    }

    func saveAll() {
        for doc in documents {
            if doc.isUntitled || (doc.filePath ?? "").isEmpty {
                if doc.isModified {
                    if let idx = documents.firstIndex(where: { $0 === doc }) {
                        selectDocument(at: idx)
                    }
                    _ = saveAsPanel(for: doc)
                }
                continue
            }
            if doc.readOnly { continue }
            if doc.isModified {
                _ = saveDocumentSynchronously(doc)
            }
        }
        refreshStatus()
    }

    func renameCurrentFile() {
        guard let doc = currentDocument, let oldPath = doc.filePath, !oldPath.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = "Rename file"
        alert.informativeText = "Enter a new name for this file:"
        alert.addButton(withTitle: "Rename")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.stringValue = URL(fileURLWithPath: oldPath).lastPathComponent
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let newName = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newName.isEmpty else { return }
        let newPath = URL(fileURLWithPath: oldPath).deletingLastPathComponent().appendingPathComponent(newName).path
        if newPath == oldPath { return }
        do {
            try FileManager.default.moveItem(atPath: oldPath, toPath: newPath)
            doc.filePath = newPath
            doc.isUntitled = false
            var recent = cfg.recentFiles
            recent.removeAll { $0 == oldPath }
            cfg.recentFiles = recent
            cfg.addRecentFile(newPath)
            doc.applyLanguageForFile()
            refreshStatus()
        } catch {
            presentError("Rename failed: \(error.localizedDescription)", title: "Rename failed")
        }
    }
}
