import SwiftUI
import AppKit

extension AppModel {

    func showFindReplacePanel() {
        if let ed = currentEditor {
            if let (start, end) = SearchEngine.selectedRange(editor: ed), end - start <= 512 {
                let sel = ed.text(inRange: start, length: end - start)
                if !sel.isEmpty && !sel.contains("\n") && !sel.contains("\r") {
                    findState.find = sel
                }
            }
        }
        findStatus = ""
        showFindReplace = true
    }

    func showFindInFilesWindow() {
        showFindInFiles = true
    }

    @discardableResult
    func selectNextMatch(forward: Bool) -> Bool {
        guard let ed = currentEditor else { return false }
        guard !findState.find.isEmpty else {
            showFindReplacePanel()
            return false
        }
        guard let match = SearchEngine.nextMatch(editor: ed, state: findState, forward: forward) else {
            findStatus = "Not found"
            showMessage("Not found")
            NSSound.beep()
            return false
        }
        let line = ed.sci(SCI_LINEFROMPOSITION, w: match.range.location)
        ed.sci(SCI_ENSUREVISIBLEENFORCEPOLICY, w: line)
        ed.sci(SCI_SETSEL, w: match.range.location, l: match.range.location + match.range.length)
        ed.sci(SCI_SCROLLCARET)
        if match.wrapped {
            findStatus = forward ? "Search wrapped to the top" : "Search wrapped to the bottom"
            showMessage(findStatus)
        } else {
            findStatus = "Match found"
        }
        refreshStatus()
        return true
    }

    func findNextAction() {
        if findState.find.isEmpty {
            showFindReplacePanel()
            return
        }
        _ = selectNextMatch(forward: true)
    }

    func findPreviousAction() {
        if findState.find.isEmpty {
            showFindReplacePanel()
            return
        }
        _ = selectNextMatch(forward: false)
    }

    func replaceAction() {
        guard let ed = currentEditor, !findState.find.isEmpty else { return }
        let replaced = SearchEngine.replaceCurrent(editor: ed, state: findState)
        let found = selectNextMatch(forward: true)
        if replaced {
            findStatus = found ? "Replaced 1 occurrence" : "Replaced 1 occurrence; no more matches"
        } else {
            findStatus = found ? "Selection did not match; found next" : "Not found"
        }
        refreshStatus()
    }

    func replaceAllAction() {
        guard let ed = currentEditor, !findState.find.isEmpty else { return }
        let count = SearchEngine.replaceAll(editor: ed, state: findState)
        findStatus = "Replaced \(count) occurrence\(count == 1 ? "" : "s")"
        if count == 0 { NSSound.beep() }
        showMessage(findStatus)
        refreshStatus()
    }

    func countMatchesAction() {
        guard let ed = currentEditor, !findState.find.isEmpty else { return }
        let count = SearchEngine.countMatches(editor: ed, state: findState)
        findStatus = "Count: \(count) match\(count == 1 ? "" : "es")"
        if count == 0 { NSSound.beep() }
    }

    func markAllMatchesAction() {
        guard let ed = currentEditor, !findState.find.isEmpty else { return }
        let count = SearchEngine.markAll(editor: ed, state: findState)
        findStatus = "Marked \(count) match\(count == 1 ? "" : "es")"
        if count == 0 { NSSound.beep() }
        showMessage(findStatus)
    }

    func clearFindMarksAction() {
        guard let ed = currentEditor else { return }
        SearchEngine.clearMarks(editor: ed)
        findStatus = "Marks cleared"
        showMessage("Marks cleared")
    }

    func goToLineAction() {
        guard let ed = currentEditor else { return }
        let alert = NSAlert()
        alert.messageText = "Go to Line"
        alert.informativeText = "Line number (1 - \(ed.lineCount())):"
        alert.addButton(withTitle: "Go")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 160, height: 24))
        field.stringValue = "\(ed.currentLine())"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        var line = Int(field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 1
        if line < 1 { line = 1 }
        ed.go(toLine: line, column: 1)
        refreshStatus()
    }

    func gotoMatchingBraceAction() {
        guard let ed = currentEditor else { return }
        let caret = ed.caretPosition()
        var match = ed.sci(SCI_BRACEMATCH, w: caret)
        if match < 0 {
            let before = ed.sci(SCI_POSITIONBEFORE, w: caret)
            if before >= 0 {
                match = ed.sci(SCI_BRACEMATCH, w: before)
            }
        }
        guard match >= 0 else {
            NSSound.beep()
            return
        }
        let line = ed.sci(SCI_LINEFROMPOSITION, w: match)
        ed.sci(SCI_ENSUREVISIBLEENFORCEPOLICY, w: line)
        ed.sci(SCI_GOTOPOS, w: match)
        ed.sci(SCI_SCROLLCARET)
        refreshStatus()
    }

    func toggleBookmarkAction() {
        currentEditor?.toggleBookmark()
    }

    func nextBookmarkAction() {
        currentEditor?.bookmarkNext(true)
        refreshStatus()
    }

    func previousBookmarkAction() {
        currentEditor?.bookmarkNext(false)
        refreshStatus()
    }

    func clearAllBookmarksAction() {
        currentEditor?.clearAllBookmarks()
        showMessage("All bookmarks cleared")
    }
}
