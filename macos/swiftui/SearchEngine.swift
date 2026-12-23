import Foundation
import AppKit

/// Scintilla search/replace implementation shared by the SwiftUI find panels and menus.
enum SearchEngine {

    static func find(editor: NppEditor, state: FindState, from: Int, to: Int) -> NSRange? {
        let pattern = state.pattern
        guard !pattern.isEmpty, from >= 0, to >= from else { return nil }
        editor.sci(SCI_SETSEARCHFLAGS, w: state.flags)
        editor.sci(SCI_SETTARGETSTART, w: from)
        editor.sci(SCI_SETTARGETEND, w: to)
        let found = pattern.withCString { ptr -> Int in
            editor.sci(SCI_SEARCHINTARGET, w: pattern.utf8.count, l: Int(bitPattern: UnsafeRawPointer(ptr)))
        }
        guard found >= 0 else { return nil }
        let ts = editor.sci(SCI_GETTARGETSTART)
        let te = editor.sci(SCI_GETTARGETEND)
        let start = max(ts, from)
        let end = max(te, start)
        return NSRange(location: start, length: end - start)
    }

    private static func advance(_ r: NSRange, limit: Int) -> Int? {
        if r.length == 0 {
            return r.location >= limit ? nil : r.location + 1
        }
        return r.location + r.length
    }

    static func findLast(editor: NppEditor, state: FindState, from: Int, to: Int) -> NSRange? {
        guard to > from else { return nil }
        var pos = from
        var best: NSRange?
        var guardCount = 0
        while pos <= to {
            guard let r = find(editor: editor, state: state, from: pos, to: to) else { break }
            if r.location + r.length > to {
                pos = r.location + 1
                guardCount += 1
                if guardCount > 2_000_000 { break }
                continue
            }
            best = r
            guard let next = advance(r, limit: to) else { break }
            pos = next > pos ? next : pos + 1
            guardCount += 1
            if guardCount > 2_000_000 { break }
        }
        return best
    }

    static func nextMatch(editor: NppEditor, state: FindState, forward: Bool) -> (range: NSRange, wrapped: Bool)? {
        let docLen = editor.sci(SCI_GETLENGTH)
        let rawStart = editor.sci(SCI_GETSELECTIONSTART)
        let rawEnd = editor.sci(SCI_GETSELECTIONEND)
        let selStart = min(rawStart, rawEnd)
        let selEnd = max(rawStart, rawEnd)
        var rangeFrom = 0
        var rangeTo = docLen
        if state.inSelection {
            guard selEnd > selStart else { return nil }
            rangeFrom = selStart
            rangeTo = selEnd
        }
        if forward {
            let anchor = max(selEnd, rangeFrom)
            if anchor <= rangeTo {
                if let r = find(editor: editor, state: state, from: anchor, to: rangeTo) {
                    return (r, false)
                }
            }
            if state.wrap && !state.inSelection {
                let upper = min(anchor, rangeTo)
                if upper >= rangeFrom, let r = find(editor: editor, state: state, from: rangeFrom, to: upper) {
                    return (r, true)
                }
                if anchor == rangeTo, let r = find(editor: editor, state: state, from: rangeFrom, to: rangeTo) {
                    return (r, true)
                }
            }
        } else {
            let anchor = min(selStart, rangeTo)
            if anchor > rangeFrom {
                if let r = findLast(editor: editor, state: state, from: rangeFrom, to: anchor) {
                    return (r, false)
                }
            }
            if state.wrap && !state.inSelection {
                let lower = max(anchor, rangeFrom)
                if let r = findLast(editor: editor, state: state, from: lower, to: rangeTo) {
                    return (r, true)
                }
            }
        }
        return nil
    }

    static func replaceRange(editor: NppEditor, state: FindState, range: NSRange) -> Int? {
        editor.sci(SCI_SETTARGETSTART, w: range.location)
        editor.sci(SCI_SETTARGETEND, w: range.location + range.length)
        let repl = state.replace
        let result: Int
        if state.regex {
            result = repl.withCString { ptr in
                editor.sci(SCI_REPLACETARGETRE, w: repl.utf8.count, l: Int(bitPattern: UnsafeRawPointer(ptr)))
            }
        } else {
            result = repl.withCString { ptr in
                editor.sci(SCI_REPLACETARGET, w: repl.utf8.count, l: Int(bitPattern: UnsafeRawPointer(ptr)))
            }
        }
        guard result >= 0 else { return nil }
        return result
    }

    static func replaceCurrent(editor: NppEditor, state: FindState) -> Bool {
        let rawStart = editor.sci(SCI_GETSELECTIONSTART)
        let rawEnd = editor.sci(SCI_GETSELECTIONEND)
        let start = min(rawStart, rawEnd)
        let end = max(rawStart, rawEnd)
        guard end > start else { return false }
        guard let r = find(editor: editor, state: state, from: start, to: end),
              r.location == start, r.length == end - start else { return false }
        guard let inserted = replaceRange(editor: editor, state: state, range: r) else { return false }
        let caret = start + inserted
        editor.sci(SCI_ENSUREVISIBLEENFORCEPOLICY, w: editor.sci(SCI_LINEFROMPOSITION, w: caret))
        editor.sci(SCI_SETSEL, w: caret, l: caret)
        editor.sci(SCI_SCROLLCARET)
        return true
    }

    static func selectedRange(editor: NppEditor) -> (Int, Int)? {
        let rawStart = editor.sci(SCI_GETSELECTIONSTART)
        let rawEnd = editor.sci(SCI_GETSELECTIONEND)
        let start = min(rawStart, rawEnd)
        let end = max(rawStart, rawEnd)
        guard end > start else { return nil }
        return (start, end)
    }

    static func replaceAll(editor: NppEditor, state: FindState) -> Int {
        guard !state.find.isEmpty else { return 0 }
        let docLen = editor.sci(SCI_GETLENGTH)
        var from = 0
        var to = docLen
        var selectionLimited = false
        if state.inSelection {
            guard let (s, e) = selectedRange(editor: editor) else { return 0 }
            from = s
            to = e
            selectionLimited = true
        }
        var replaced = 0
        var pos = from
        var guardCount = 0
        editor.sci(SCI_BEGINUNDOACTION)
        while pos <= to {
            guard let r = find(editor: editor, state: state, from: pos, to: to) else { break }
            guard let inserted = replaceRange(editor: editor, state: state, range: r) else { break }
            replaced += 1
            if selectionLimited { to += inserted - r.length }
            if r.length == 0 && inserted == 0 {
                if r.location >= to { break }
                pos = r.location + 1
            } else {
                pos = r.location + inserted
            }
            if pos > editor.sci(SCI_GETLENGTH) { break }
            guardCount += 1
            if guardCount > 2_000_000 { break }
        }
        editor.sci(SCI_ENDUNDOACTION)
        let newLen = editor.sci(SCI_GETLENGTH)
        if !selectionLimited {
            let selStart = editor.sci(SCI_GETSELECTIONSTART)
            if selStart > newLen {
                editor.sci(SCI_SETSEL, w: newLen, l: newLen)
            }
        }
        return replaced
    }

    static func countMatches(editor: NppEditor, state: FindState) -> Int {
        guard !state.find.isEmpty else { return 0 }
        var from = 0
        var to = editor.sci(SCI_GETLENGTH)
        if state.inSelection {
            guard let (s, e) = selectedRange(editor: editor) else { return 0 }
            from = s
            to = e
        }
        var count = 0
        var pos = from
        var guardCount = 0
        while pos <= to {
            guard let r = find(editor: editor, state: state, from: pos, to: to) else { break }
            count += 1
            guard let next = advance(r, limit: to) else { break }
            pos = next
            guardCount += 1
            if guardCount > 5_000_000 { break }
        }
        return count
    }

    static func markAll(editor: NppEditor, state: FindState) -> Int {
        let docLen = editor.sci(SCI_GETLENGTH)
        editor.sci(SCI_SETINDICATORCURRENT, w: 31)
        editor.sci(SCI_INDICATORCLEARRANGE, w: 0, l: docLen)
        guard !state.find.isEmpty else { return 0 }
        var from = 0
        var to = docLen
        if state.inSelection {
            guard let (s, e) = selectedRange(editor: editor) else { return 0 }
            from = s
            to = e
        }
        var count = 0
        var pos = from
        while pos <= to && count < 20000 {
            guard let r = find(editor: editor, state: state, from: pos, to: to) else { break }
            if r.length > 0 {
                editor.sci(SCI_INDICATORFILLRANGE, w: r.location, l: r.length)
            }
            count += 1
            guard let next = advance(r, limit: to) else { break }
            pos = next
        }
        return count
    }

    static func clearMarks(editor: NppEditor) {
        editor.sci(SCI_SETINDICATORCURRENT, w: 31)
        editor.sci(SCI_INDICATORCLEARRANGE, w: 0, l: editor.sci(SCI_GETLENGTH))
    }
}
