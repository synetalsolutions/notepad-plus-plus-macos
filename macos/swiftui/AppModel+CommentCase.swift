import SwiftUI
import AppKit

extension NppEditor {
    func sciInsertText(_ text: String, at position: Int) {
        text.withCString { ptr in
            sci(SCI_INSERTTEXT, w: position, l: Int(bitPattern: UnsafeRawPointer(ptr)))
        }
    }
}

extension AppModel {

    // MARK: Line range helpers

    func selectedLineRange(_ ed: NppEditor) -> (first: Int, last: Int, hasSelection: Bool) {
        let (selStart, selEnd) = sortedSelection(ed)
        let lineCount = Int(ed.lineCount())
        if selEnd <= selStart {
            let line = ed.sci(SCI_LINEFROMPOSITION, w: selStart)
            return (line, line, false)
        }
        let startLine = ed.sci(SCI_LINEFROMPOSITION, w: selStart)
        var endLine = ed.sci(SCI_LINEFROMPOSITION, w: selEnd)
        if endLine >= lineCount { endLine = lineCount - 1 }
        if endLine > startLine {
            let endLineStart = ed.sci(SCI_POSITIONFROMLINE, w: endLine)
            if selEnd == endLineStart { endLine -= 1 }
        }
        return (startLine, endLine, true)
    }

    func selectLines(_ ed: NppEditor, first: Int, last: Int) {
        let lines = Int(ed.lineCount())
        guard lines > 0 else { return }
        let f = max(0, min(first, lines - 1))
        let l = max(f, min(last, lines - 1))
        let start = ed.sci(SCI_POSITIONFROMLINE, w: f)
        let end = ed.sci(SCI_GETLINEENDPOSITION, w: l)
        ed.sci(SCI_SETSEL, w: start, l: end)
    }

    // MARK: Comments

    func toggleSingleLineCommentAction() {
        guard let ed = currentEditor, let doc = currentDocument else { return }
        let comment = doc.language.commentLine
        guard !comment.isEmpty else {
            showMessage("Single-line comment is not defined for \(doc.language.displayName)")
            NSSound.beep()
            return
        }
        let range = selectedLineRange(ed)
        let firstLine = range.first
        let lastLine = range.last
        let count = lastLine - firstLine + 1
        guard count > 0 else { return }

        struct LineInfo {
            let ws: Int
            let content: String
            let rest: String
            let commented: Bool
        }
        var infos: [LineInfo] = []
        var hasNonEmpty = false
        var allCommented = true
        for line in firstLine...lastLine {
            let content = lineText(ed, line)
            var ws = 0
            for ch in content {
                if ch == " " || ch == "\t" { ws += 1 } else { break }
            }
            let rest = String(content.dropFirst(ws))
            let commented = rest.hasPrefix(comment)
            if !rest.isEmpty {
                hasNonEmpty = true
                if !commented { allCommented = false }
            }
            infos.append(LineInfo(ws: ws, content: content, rest: rest, commented: commented))
        }
        if !hasNonEmpty { allCommented = false }

        ed.sci(SCI_BEGINUNDOACTION)
        if allCommented {
            for i in stride(from: count - 1, through: 0, by: -1) {
                let info = infos[i]
                guard info.commented else { continue }
                let line = firstLine + i
                let lineStart = ed.sci(SCI_POSITIONFROMLINE, w: line)
                let wsStr = String(info.content.prefix(info.ws))
                var removeCount = comment.count
                let after = info.rest.dropFirst(comment.count)
                if let first = after.first, first == " " { removeCount += 1 }
                let removeStr = String(info.rest.prefix(removeCount))
                let startByte = lineStart + wsStr.utf8.count
                let lenByte = removeStr.utf8.count
                ed.sci(SCI_SETTARGETSTART, w: startByte)
                ed.sci(SCI_SETTARGETEND, w: startByte + lenByte)
                _ = ed.sciStringLength(SCI_REPLACETARGET, "")
            }
        } else {
            for i in stride(from: count - 1, through: 0, by: -1) {
                let info = infos[i]
                guard !info.commented else { continue }
                let line = firstLine + i
                let lineStart = ed.sci(SCI_POSITIONFROMLINE, w: line)
                let wsStr = String(info.content.prefix(info.ws))
                let insertText = info.rest.isEmpty ? comment : comment + " "
                ed.sciInsertText(insertText, at: lineStart + wsStr.utf8.count)
            }
        }
        ed.sci(SCI_ENDUNDOACTION)
        selectLines(ed, first: firstLine, last: lastLine)
        refreshStatus()
    }

    func toggleBlockCommentAction() {
        guard let ed = currentEditor, let doc = currentDocument else { return }
        let startTok = doc.language.commentStart
        let endTok = doc.language.commentEnd
        guard !startTok.isEmpty, !endTok.isEmpty else {
            showMessage("Block comment is not defined for \(doc.language.displayName)")
            NSSound.beep()
            return
        }
        let (selStart, selEnd) = sortedSelection(ed)
        ed.sci(SCI_BEGINUNDOACTION)
        if selEnd == selStart {
            replaceSelection(ed, with: startTok + endTok, select: false)
            let caret = selStart + startTok.utf8.count
            ed.sci(SCI_SETSEL, w: caret, l: caret)
        } else {
            let selected = ed.text(inRange: selStart, length: selEnd - selStart)
            if selected.hasPrefix(startTok) && selected.hasSuffix(endTok) && selected.count >= startTok.count + endTok.count {
                let inner = String(selected.dropFirst(startTok.count).dropLast(endTok.count))
                replaceSelection(ed, with: inner, select: true)
            } else {
                replaceSelection(ed, with: startTok + selected + endTok, select: true)
            }
        }
        ed.sci(SCI_ENDUNDOACTION)
        refreshStatus()
    }

    // MARK: Case conversion

    func transformSelection(_ transform: (String) -> String) {
        guard let ed = currentEditor else { return }
        var (start, end) = sortedSelection(ed)
        if end == start {
            let pos = ed.caretPosition()
            let ws = ed.sci(SCI_WORDSTARTPOSITION, w: pos, l: 1)
            let we = ed.sci(SCI_WORDENDPOSITION, w: pos, l: 1)
            guard we > ws else { NSSound.beep(); return }
            start = ws
            end = we
        }
        let original = ed.text(inRange: start, length: end - start)
        guard !original.isEmpty else { return }
        let transformed = transform(original)
        guard transformed != original else { return }
        ed.sci(SCI_BEGINUNDOACTION)
        ed.sci(SCI_SETSEL, w: start, l: end)
        _ = ed.sciStringLength(SCI_REPLACESEL, transformed)
        ed.sci(SCI_ENDUNDOACTION)
        ed.sci(SCI_SETSEL, w: start, l: start + transformed.utf8.count)
        refreshStatus()
    }

    func toUpperCaseAction() {
        transformSelection { $0.uppercased() }
    }

    func toLowerCaseAction() {
        transformSelection { $0.lowercased() }
    }

    func properCaseAction() {
        transformSelection { s in
            var out = ""
            var startOfWord = true
            for ch in s {
                if ch.isLetter {
                    out += startOfWord ? ch.uppercased() : String(ch)
                    startOfWord = false
                } else {
                    out.append(ch)
                    startOfWord = !ch.isNumber
                }
            }
            return out
        }
    }

    func sentenceCaseAction() {
        transformSelection { s in
            var out = ""
            var capitalizeNext = true
            for ch in s.lowercased() {
                if ch.isLetter {
                    out += capitalizeNext ? ch.uppercased() : String(ch)
                    capitalizeNext = false
                } else {
                    out.append(ch)
                    if ch == "." || ch == "!" || ch == "?" {
                        capitalizeNext = true
                    } else if !ch.isWhitespace && ch != "\"" && ch != "'" && ch != ")" && ch != "]" {
                        capitalizeNext = false
                    }
                }
            }
            return out
        }
    }

    func invertCaseAction() {
        transformSelection { s in
            var out = ""
            for ch in s {
                let upper = ch.uppercased()
                let lower = ch.lowercased()
                if upper.count == 1 && lower.count == 1 && upper != lower {
                    out += (ch == Character(upper)) ? lower : upper
                } else {
                    out.append(ch)
                }
            }
            return out
        }
    }
}
