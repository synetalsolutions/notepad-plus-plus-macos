import SwiftUI
import AppKit

extension AppModel {

    // MARK: Whitespace trimming

    func trimLines(trailing: Bool, leading: Bool, wholeDocument: Bool) {
        guard let ed = currentEditor else { return }
        var firstLine = 0
        var lastLine = 0
        let range = selectedLineRange(ed)
        if wholeDocument || !range.hasSelection {
            firstLine = 0
            lastLine = Int(ed.lineCount()) - 1
        } else {
            firstLine = range.first
            lastLine = range.last
        }
        guard lastLine >= firstLine else { return }
        ed.sci(SCI_BEGINUNDOACTION)
        for line in stride(from: lastLine, through: firstLine, by: -1) {
            let lineStart = ed.sci(SCI_POSITIONFROMLINE, w: line)
            let lineEnd = ed.sci(SCI_GETLINEENDPOSITION, w: line)
            guard lineEnd >= lineStart else { continue }
            let content = ed.text(inRange: lineStart, length: lineEnd - lineStart)
            var trimmed = content
            if trailing {
                while let last = trimmed.last, last == " " || last == "\t" {
                    trimmed.removeLast()
                }
            }
            if leading {
                while let first = trimmed.first, first == " " || first == "\t" {
                    trimmed.removeFirst()
                }
            }
            if trimmed != content {
                ed.sci(SCI_SETTARGETSTART, w: lineStart)
                ed.sci(SCI_SETTARGETEND, w: lineEnd)
                _ = ed.sciStringLength(SCI_REPLACETARGET, trimmed)
            }
        }
        ed.sci(SCI_ENDUNDOACTION)
        refreshStatus()
        showMessage("Whitespace trimmed")
    }

    func trimTrailingSpaceAction() { trimLines(trailing: true, leading: false, wholeDocument: false) }
    func trimLeadingSpaceAction() { trimLines(trailing: false, leading: true, wholeDocument: false) }
    func trimBothSpaceAction() { trimLines(trailing: true, leading: true, wholeDocument: false) }

    // MARK: Line-based transforms

    func transformLines(_ transform: ([String]) -> [String]) {
        guard let ed = currentEditor, let doc = currentDocument else { return }
        var firstLine = 0
        var lastLine = 0
        let range = selectedLineRange(ed)
        let lineCount = Int(ed.lineCount())
        if range.hasSelection {
            firstLine = range.first
            lastLine = range.last
        } else {
            firstLine = 0
            lastLine = lineCount - 1
            if lastLine > 0 && lineText(ed, lastLine).isEmpty {
                lastLine -= 1
            }
        }
        guard lastLine >= firstLine else { return }
        var lines: [String] = []
        for line in firstLine...lastLine {
            lines.append(lineText(ed, line))
        }
        let newLines = transform(lines)
        let eol = eolString(doc.eolMode)
        let joined = newLines.joined(separator: eol)
        let rangeStart = ed.sci(SCI_POSITIONFROMLINE, w: firstLine)
        let rangeEnd = ed.sci(SCI_GETLINEENDPOSITION, w: lastLine)
        guard rangeEnd >= rangeStart else { return }
        let old = ed.text(inRange: rangeStart, length: rangeEnd - rangeStart)
        if joined == old { return }
        ed.sci(SCI_BEGINUNDOACTION)
        ed.sci(SCI_SETSEL, w: rangeStart, l: rangeEnd)
        _ = ed.sciStringLength(SCI_REPLACESEL, joined)
        ed.sci(SCI_ENDUNDOACTION)
        ed.sci(SCI_SETSEL, w: rangeStart, l: rangeStart + joined.utf8.count)
        refreshStatus()
    }

    func removeEmptyLinesAction() {
        transformLines { lines in
            lines.filter { !$0.isEmpty }
        }
    }

    func removeEmptyLinesContainingBlankAction() {
        transformLines { lines in
            lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        }
    }

    func removeDuplicateLinesAction() {
        transformLines { lines in
            var seen = Set<String>()
            var out: [String] = []
            for line in lines where !seen.contains(line) {
                seen.insert(line)
                out.append(line)
            }
            return out
        }
    }

    func sortLinesAscendingAction() {
        transformLines { lines in
            lines.sorted { a, b in
                let r = a.caseInsensitiveCompare(b)
                return r == .orderedSame ? a < b : r == .orderedAscending
            }
        }
    }

    func sortLinesDescendingAction() {
        transformLines { lines in
            lines.sorted { a, b in
                let r = b.caseInsensitiveCompare(a)
                return r == .orderedSame ? a > b : r == .orderedAscending
            }
        }
    }
}
