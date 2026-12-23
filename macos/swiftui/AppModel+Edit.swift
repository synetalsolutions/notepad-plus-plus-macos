import SwiftUI
import AppKit

extension AppModel {

    // MARK: Clipboard / undo

    func undoAction() { currentEditor?.sci(SCI_UNDO) }
    func redoAction() { currentEditor?.sci(SCI_REDO) }

    func cutAction() {
        guard let ed = currentEditor else { return }
        if ed.selectionLength() == 0 { NSSound.beep(); return }
        ed.sci(SCI_CUT)
    }

    func copyAction() {
        guard let ed = currentEditor else { return }
        if ed.selectionLength() == 0 { NSSound.beep(); return }
        ed.sci(SCI_COPY)
    }

    func pasteAction() { currentEditor?.sci(SCI_PASTE) }
    func deleteSelectionAction() { currentEditor?.sci(SCI_CLEAR) }
    func selectAllAction() { currentEditor?.sci(SCI_SELECTALL) }

    func toggleOverwriteAction() {
        guard let ed = currentEditor else { return }
        let on = ed.sci(SCI_GETOVERTYPE) != 0
        ed.sci(SCI_SETOVERTYPE, w: on ? 0 : 1)
        refreshStatus()
    }

    // MARK: Line operations

    func duplicateLineAction() { currentEditor?.sci(SCI_LINEDUPLICATE) }
    func deleteCurrentLineAction() { currentEditor?.sci(SCI_LINEDELETE) }
    func transposeLineAction() { currentEditor?.sci(SCI_LINETRANSPOSE) }
    func moveLineUpAction() { currentEditor?.sci(SCI_MOVESELECTEDLINESUP) }
    func moveLineDownAction() { currentEditor?.sci(SCI_MOVESELECTEDLINESDOWN) }
    func indentSelectionAction() { currentEditor?.sci(SCI_LINEINDENT) }
    func unindentSelectionAction() { currentEditor?.sci(SCI_LINEDEDENT) }

    func joinLinesAction() {
        guard let ed = currentEditor else { return }
        let pos = ed.caretPosition()
        let line = ed.sci(SCI_LINEFROMPOSITION, w: pos)
        guard line < ed.lineCount() - 1 else { NSSound.beep(); return }
        let lineEnd = ed.sci(SCI_GETLINEENDPOSITION, w: line)
        let nextStart = ed.sci(SCI_POSITIONFROMLINE, w: line + 1)
        let nextEnd = ed.sci(SCI_GETLINEENDPOSITION, w: line + 1)
        guard nextEnd >= nextStart else { NSSound.beep(); return }
        let nextText = ed.text(inRange: nextStart, length: nextEnd - nextStart)
            .trimmingCharacters(in: .whitespaces)
        let joined = nextText.isEmpty ? "" : " " + nextText
        ed.sci(SCI_BEGINUNDOACTION)
        ed.sci(SCI_SETTARGETSTART, w: lineEnd)
        ed.sci(SCI_SETTARGETEND, w: nextEnd)
        _ = ed.sciStringLength(SCI_REPLACETARGET, joined)
        ed.sci(SCI_ENDUNDOACTION)
        ed.sci(SCI_GOTOPOS, w: lineEnd + joined.utf8.count)
        refreshStatus()
    }

    // MARK: Date / time

    private func insertTextAtCaret(_ text: String) {
        guard let ed = currentEditor else { return }
        ed.sci(SCI_BEGINUNDOACTION)
        _ = ed.sciStringLength(SCI_REPLACESEL, text)
        ed.sci(SCI_ENDUNDOACTION)
        refreshStatus()
    }

    func insertDateTimeShortAction() {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        insertTextAtCaret(fmt.string(from: Date()))
    }

    func insertDateTimeLongAction() {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"
        insertTextAtCaret(fmt.string(from: Date()))
    }

    // MARK: EOL conversion

    func convertEOL(_ mode: Int32, name: String) {
        guard let doc = currentDocument else { return }
        doc.convertEOL(mode)
        refreshStatus()
        showMessage("Converted to \(name)")
    }

    func convertEOLWindowsAction() { convertEOL(SC_EOL_CRLF, name: "Windows (CR LF)") }
    func convertEOLUnixAction() { convertEOL(SC_EOL_LF, name: "Unix (LF)") }
    func convertEOLMacAction() { convertEOL(SC_EOL_CR, name: "Macintosh (CR)") }

    // MARK: Macros

    func toggleMacroRecordingAction() {
        guard let ed = currentEditor else { return }
        if ed.isRecordingMacro() {
            ed.stopMacroRecording()
            showMessage("Macro recording stopped (\(ed.macroActionCount()) actions)")
        } else {
            ed.startMacroRecording()
            showMessage("Recording macro... choose Macro > Start / Stop Recording when done")
        }
    }

    func playMacroAction() {
        guard let ed = currentEditor, ed.playMacro() else {
            showMessage("No macro recorded")
            NSSound.beep()
            return
        }
        showMessage("Macro played")
    }

    // MARK: Selection helpers for other extensions

    func sortedSelection(_ ed: NppEditor) -> (start: Int, end: Int) {
        let a = ed.sci(SCI_GETSELECTIONSTART)
        let b = ed.sci(SCI_GETSELECTIONEND)
        return (min(a, b), max(a, b))
    }

    func replaceSelection(_ ed: NppEditor, with text: String, select: Bool = true) {
        let (start, end) = sortedSelection(ed)
        ed.sci(SCI_SETSEL, w: start, l: end)
        _ = ed.sciStringLength(SCI_REPLACESEL, text)
        if select {
            let newEnd = start + text.utf8.count
            ed.sci(SCI_SETSEL, w: start, l: newEnd)
        }
    }

    func lineText(_ ed: NppEditor, _ line: Int) -> String {
        let start = ed.sci(SCI_POSITIONFROMLINE, w: line)
        let end = ed.sci(SCI_GETLINEENDPOSITION, w: line)
        if end <= start { return "" }
        return ed.text(inRange: start, length: end - start)
    }
}
