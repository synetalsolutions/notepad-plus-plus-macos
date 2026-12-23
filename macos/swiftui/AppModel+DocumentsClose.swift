import SwiftUI
import AppKit

extension AppModel {

    // MARK: Close / reload / trash

    @discardableResult
    func confirmClose(_ doc: NppDocument) -> Bool {
        guard doc.isModified else { return true }
        if let idx = documents.firstIndex(where: { $0 === doc }) {
            selectedIndex = idx
            refreshStatus()
        }
        let alert = NSAlert()
        alert.messageText = "Save changes to \"\(doc.displayTitle())\" before closing?"
        alert.informativeText = "Your changes will be lost if you don't save them."
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Don't Save")
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            return saveDocumentSynchronously(doc)
        }
        if response == .alertSecondButtonReturn {
            return false
        }
        return true
    }

    func closeDocument(at index: Int) {
        guard index >= 0 && index < documents.count else { return }
        let doc = documents[index]
        selectedIndex = index
        refreshStatus()
        guard confirmClose(doc) else { return }
        doc.editor.delegate = nil
        documents.remove(at: index)
        if documents.isEmpty {
            let fresh = makeUntitledDocument()
            documents.append(fresh)
            selectedIndex = 0
        } else {
            selectedIndex = min(index, documents.count - 1)
        }
        refreshStatus()
        focusCurrentEditor()
    }

    func closeCurrentDocument() {
        closeDocument(at: selectedIndex)
    }

    func closeAllDocuments() {
        for doc in documents {
            guard confirmClose(doc) else { return }
        }
        for doc in documents {
            doc.editor.delegate = nil
        }
        documents.removeAll()
        let fresh = makeUntitledDocument()
        documents.append(fresh)
        selectedIndex = 0
        refreshStatus()
        focusCurrentEditor()
    }

    func closeOtherTabs(keeping index: Int) {
        guard index >= 0 && index < documents.count else { return }
        let keep = documents[index]
        for doc in documents where doc !== keep {
            guard confirmClose(doc) else { return }
        }
        var remaining: [NppDocument] = []
        for doc in documents {
            if doc !== keep { doc.editor.delegate = nil } else { remaining.append(doc) }
        }
        documents = remaining
        selectedIndex = 0
        refreshStatus()
        focusCurrentEditor()
    }

    func closeTabsToLeft(of index: Int) {
        guard index >= 0 && index < documents.count else { return }
        let keep = documents[index]
        let toClose = Array(documents[0..<index])
        for doc in toClose {
            guard confirmClose(doc) else { return }
        }
        var remaining: [NppDocument] = [keep]
        if index + 1 < documents.count {
            remaining.append(contentsOf: documents[(index + 1)...])
        }
        for doc in toClose { doc.editor.delegate = nil }
        documents = remaining
        selectedIndex = 0
        refreshStatus()
        focusCurrentEditor()
    }

    func closeTabsToRight(of index: Int) {
        guard index >= 0 && index < documents.count else { return }
        let keep = documents[index]
        let toClose = Array(documents[(index + 1)...])
        for doc in toClose {
            guard confirmClose(doc) else { return }
        }
        let remaining = Array(documents[0...index])
        for doc in toClose { doc.editor.delegate = nil }
        documents = remaining
        selectedIndex = index
        refreshStatus()
        focusCurrentEditor()
    }

    func reloadCurrentFromDisk() {
        guard let doc = currentDocument, let path = doc.filePath, !path.isEmpty else { return }
        if doc.isModified {
            let alert = NSAlert()
            alert.messageText = "Reload \"\(doc.displayTitle())\" from disk?"
            alert.informativeText = "Any unsaved changes will be lost."
            alert.addButton(withTitle: "Reload")
            alert.addButton(withTitle: "Cancel")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        if doc.loadPath(path) {
            refreshStatus()
        } else {
            presentError("Could not reload \"\(doc.displayTitle())\".", title: "Reload failed")
        }
    }

    func moveCurrentToTrash() {
        guard let doc = currentDocument, let path = doc.filePath, !path.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = "Move \"\(doc.displayTitle())\" to the Trash?"
        alert.addButton(withTitle: "Move to Trash")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil)
            let title = doc.displayTitle()
            doc.untitledName = title
            doc.filePath = nil
            doc.isUntitled = true
            doc.isModified = false
            doc.editor.sci(SCI_SETSAVEPOINT)
            refreshStatus()
        } catch {
            presentError("Could not move the file to the Trash: \(error.localizedDescription)", title: "Trash failed")
        }
    }

    func revealCurrentInFinder() {
        guard let doc = currentDocument else { return }
        if let path = doc.filePath, !path.isEmpty {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: NSHomeDirectory()))
        }
    }

    func copyCurrentFilePath() {
        guard let doc = currentDocument else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(doc.filePath ?? doc.displayTitle(), forType: .string)
    }

    // MARK: Language / encoding

    func setEncoding(_ name: String) {
        guard let doc = currentDocument else { return }
        if doc.encoding == name { return }
        doc.setEncoding(name, markModified: true)
        refreshStatus()
        showMessage("Encoding set to \(name)")
    }

    func selectLanguage(named name: String) {
        guard let doc = currentDocument, let lang = cfg.languageNamed(name) else { return }
        doc.language = lang
        doc.editor.redoLanguageStyling()
        refreshStatus()
        showMessage("Language set to \(lang.displayName)")
    }
}
