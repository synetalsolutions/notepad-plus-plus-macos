import SwiftUI
import AppKit
import CryptoKit

private var markPositions: [Int: [Int]] = [:]

enum LineSortMode {
    case lexAscending, lexDescending
    case lexCaseInsensitiveAscending, lexCaseInsensitiveDescending
    case localeAscending, localeDescending
    case integerAscending, integerDescending
    case decimalCommaAscending, decimalCommaDescending
    case decimalDotAscending, decimalDotDescending
    case lengthAscending, lengthDescending
}

enum BookmarkLineAction {
    case cut, copy, pasteReplace, delete, deleteUnmarked
}

enum DocumentSortMode {
    case nameAscending, nameDescending
    case pathAscending, pathDescending
    case typeAscending, typeDescending
    case sizeAscending, sizeDescending
    case modifiedAscending, modifiedDescending
}

extension AppModel {

    // MARK: - File extras

    func openTerminalAtCurrentDirectory() {
#if MAS_BUILD
        showMessage("Opening Terminal is not available in the App Store version")
        return
#else
        let dir: String
        if let path = currentDocument?.filePath, !path.isEmpty {
            dir = URL(fileURLWithPath: path).deletingLastPathComponent().path
        } else {
            dir = NSHomeDirectory()
        }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = ["-a", "Terminal", dir]
        try? task.run()
#endif
    }

    func openFolderAsWorkspace() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            workspaceRoot = url
            activePanel = .workspace
        }
    }

    func openCurrentInDefaultViewer() {
        guard let doc = currentDocument else { return }
        if let path = doc.filePath, !path.isEmpty {
            NSWorkspace.shared.open(URL(fileURLWithPath: path))
        } else {
            showMessage("Save the file first")
        }
    }

    func openCurrentInBrowser(named appName: String) {
        guard let doc = currentDocument, let path = doc.filePath, !path.isEmpty else { return }
        let fileURL = URL(fileURLWithPath: path)
        let bundleIDs = ["Firefox": "org.mozilla.firefox", "Google Chrome": "com.google.Chrome", "Microsoft Edge": "com.microsoft.edgemac"]
        if let bundleID = bundleIDs[appName], let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            NSWorkspace.shared.open([fileURL], withApplicationAt: appURL, configuration: NSWorkspace.OpenConfiguration())
        } else {
            NSWorkspace.shared.open(fileURL)
        }
    }

    func closeOtherUnmodifiedTabs(keeping index: Int) {
        guard index >= 0 && index < documents.count else { return }
        let keep = documents[index]
        var remaining: [NppDocument] = []
        for doc in documents {
            if doc === keep || doc.isModified {
                remaining.append(doc)
            } else {
                doc.editor.delegate = nil
            }
        }
        documents = remaining
        selectedIndex = documents.firstIndex(where: { $0 === keep }) ?? 0
        refreshStatus()
        focusCurrentEditor()
    }

    func closeUnchangedTabs() {
        let current = currentDocument
        var remaining: [NppDocument] = []
        for doc in documents {
            if doc.isModified || doc === current {
                remaining.append(doc)
            } else {
                doc.editor.delegate = nil
            }
        }
        if remaining.isEmpty {
            let fresh = makeUntitledDocument()
            remaining = [fresh]
        }
        documents = remaining
        if let current = current, let idx = documents.firstIndex(where: { $0 === current }) {
            selectedIndex = idx
        } else {
            selectedIndex = 0
        }
        refreshStatus()
        focusCurrentEditor()
    }

    func saveSessionPanel() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "session.json"
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            let paths = documents.compactMap { $0.filePath }.filter { !$0.isEmpty }
            if let data = try? JSONSerialization.data(withJSONObject: paths, options: [.prettyPrinted]) {
                try? data.write(to: url)
                showMessage("Session saved")
            }
        }
    }

    func loadSessionPanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            if let data = try? Data(contentsOf: url),
               let paths = try? JSONSerialization.jsonObject(with: data) as? [String] {
                for path in paths where FileManager.default.fileExists(atPath: path) {
                    _ = openPath(path)
                }
                showMessage("Session loaded (\(paths.count) files)")
            } else {
                presentError("Could not read session file.", title: "Load Session")
            }
        }
    }

    func printCurrentDocument() {
        guard let ed = currentEditor else { return }
        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 612, height: 792))
        textView.string = ed.text()
        textView.font = NSFont.monospacedSystemFont(ofSize: 10, weight: .regular)
        let op = NSPrintOperation(view: textView)
        op.run()
    }

    // MARK: - Edit extras

    func toggleBeginEndSelect() {
        guard let ed = currentEditor else { return }
        if let begin = beginSelectPos {
            let pos = ed.caretPosition()
            ed.sci(SCI_SETSEL, w: min(begin, pos), l: max(begin, pos))
            beginSelectPos = nil
            showMessage("End select")
        } else {
            beginSelectPos = ed.caretPosition()
            showMessage("Begin select")
        }
    }

    func insertDateTimeCustomizedAction() {
        let alert = NSAlert()
        alert.messageText = "Date Time (customized)"
        alert.informativeText = "Enter a Unicode date format (e.g. yyyy-MM-dd HH:mm:ss):"
        alert.addButton(withTitle: "Insert")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = "yyyy-MM-dd HH:mm:ss"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let fmt = DateFormatter()
        fmt.dateFormat = field.stringValue
        let str = fmt.string(from: Date())
        currentEditor?.sci(SCI_BEGINUNDOACTION)
        _ = currentEditor?.sciStringLength(SCI_REPLACESEL, str)
        currentEditor?.sci(SCI_ENDUNDOACTION)
        refreshStatus()
    }

    private func copyToClipboard(_ string: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(string, forType: .string)
        clipboardHistory.removeAll { $0 == string }
        clipboardHistory.insert(string, at: 0)
        if clipboardHistory.count > 30 { clipboardHistory.removeLast() }
    }

    func copyCurrentFullPathToClipboard() {
        copyToClipboard(currentDocument?.filePath ?? currentDocument?.displayTitle() ?? "")
        showMessage("Full file path copied")
    }

    func copyCurrentFilenameToClipboard() {
        copyToClipboard(currentDocument?.displayTitle() ?? "")
        showMessage("Filename copied")
    }

    func copyCurrentDirectoryToClipboard() {
        let dir: String
        if let path = currentDocument?.filePath, !path.isEmpty {
            dir = URL(fileURLWithPath: path).deletingLastPathComponent().path
        } else {
            dir = NSHomeDirectory()
        }
        copyToClipboard(dir)
        showMessage("Directory path copied")
    }

    func copyAllFilenamesToClipboard() {
        let names = documents.map { $0.displayTitle() }.joined(separator: "\n")
        copyToClipboard(names)
        showMessage("All filenames copied")
    }

    func copyAllPathsToClipboard() {
        let paths = documents.map { $0.filePath ?? $0.displayTitle() }.joined(separator: "\n")
        copyToClipboard(paths)
        showMessage("All file paths copied")
    }

    func performCaseCommand(_ command: String) {
        switch command {
        case "IDM_EDIT_UPPERCASE": toUpperCaseAction()
        case "IDM_EDIT_LOWERCASE": toLowerCaseAction()
        case "IDM_EDIT_PROPERCASE_FORCE", "IDM_EDIT_PROPERCASE_BLEND": properCaseAction()
        case "IDM_EDIT_SENTENCECASE_FORCE", "IDM_EDIT_SENTENCECASE_BLEND": sentenceCaseAction()
        case "IDM_EDIT_INVERTCASE": invertCaseAction()
        case "IDM_EDIT_RANDOMCASE":
            transformSelection { s in
                String(s.map { ch in
                    if ch.isLetter {
                        return Bool.random() ? Character(ch.uppercased()) : Character(ch.lowercased())
                    }
                    return ch
                })
            }
        default: break
        }
    }

    func removeConsecutiveDuplicateLinesAction() {
        transformLines { lines in
            var out: [String] = []
            var last: String? = nil
            for line in lines {
                if line != last { out.append(line) }
                last = line
            }
            return out
        }
    }

    func reverseLineOrderAction() {
        transformLines { $0.reversed() }
    }

    func randomizeLineOrderAction() {
        transformLines { $0.shuffled() }
    }

    func insertBlankLine(above: Bool) {
        guard let ed = currentEditor, let doc = currentDocument else { return }
        let line = Int(ed.currentLine()) - 1
        let eol = eolString(doc.eolMode)
        let lineStart = ed.sci(SCI_POSITIONFROMLINE, w: line)
        let lineEnd = ed.sci(SCI_GETLINEENDPOSITION, w: line)
        ed.sci(SCI_BEGINUNDOACTION)
        if above {
            ed.sciInsertText(eol, at: lineStart)
            ed.sci(SCI_GOTOPOS, w: lineStart)
        } else {
            let pos = lineEnd
            ed.sciInsertText(eol, at: pos)
            ed.sci(SCI_GOTOPOS, w: pos)
        }
        ed.sci(SCI_ENDUNDOACTION)
        refreshStatus()
    }

    func sortLinesVariant(_ mode: LineSortMode) {
        transformLines { lines in
            let indexed = Array(lines.enumerated())
            func compareValues(_ a: String, _ b: String) -> ComparisonResult {
                switch mode {
                case .lexAscending: return a.compare(b)
                case .lexDescending: return b.compare(a)
                case .lexCaseInsensitiveAscending:
                    let r = a.caseInsensitiveCompare(b)
                    return r == .orderedSame ? a.compare(b) : r
                case .lexCaseInsensitiveDescending:
                    let r = b.caseInsensitiveCompare(a)
                    return r == .orderedSame ? b.compare(a) : r
                case .localeAscending: return a.localizedCompare(b)
                case .localeDescending: return b.localizedCompare(a)
                case .integerAscending, .integerDescending:
                    let av = Int(a.trimmingCharacters(in: .whitespaces)) ?? 0
                    let bv = Int(b.trimmingCharacters(in: .whitespaces)) ?? 0
                    if av == bv { return .orderedSame }
                    let asc = av < bv
                    let isAsc = mode == .integerAscending
                    return (asc == isAsc) ? .orderedAscending : .orderedDescending
                case .decimalCommaAscending, .decimalCommaDescending:
                    let ax = Double(a.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) ?? 0
                    let bx = Double(b.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) ?? 0
                    if ax == bx { return .orderedSame }
                    let asc = ax < bx
                    let isAsc = mode == .decimalCommaAscending
                    return (asc == isAsc) ? .orderedAscending : .orderedDescending
                case .decimalDotAscending, .decimalDotDescending:
                    let ax = Double(a.trimmingCharacters(in: .whitespaces)) ?? 0
                    let bx = Double(b.trimmingCharacters(in: .whitespaces)) ?? 0
                    if ax == bx { return .orderedSame }
                    let asc = ax < bx
                    let isAsc = mode == .decimalDotAscending
                    return (asc == isAsc) ? .orderedAscending : .orderedDescending
                case .lengthAscending:
                    if a.count == b.count { return a.compare(b) }
                    return a.count < b.count ? .orderedAscending : .orderedDescending
                case .lengthDescending:
                    if a.count == b.count { return b.compare(a) }
                    return a.count > b.count ? .orderedAscending : .orderedDescending
                }
            }
            return indexed.sorted { x, y in
                let r = compareValues(x.element, y.element)
                if r == .orderedSame { return x.offset < y.offset }
                return r == .orderedAscending
            }.map { $0.element }
        }
    }

    // MARK: - Comment variants

    func adjustSingleLineComment(add: Bool) {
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
        guard lastLine >= firstLine else { return }
        ed.sci(SCI_BEGINUNDOACTION)
        for line in stride(from: lastLine, through: firstLine, by: -1) {
            let lineStart = ed.sci(SCI_POSITIONFROMLINE, w: line)
            let content = lineText(ed, line)
            var ws = 0
            for ch in content { if ch == " " || ch == "\t" { ws += 1 } else { break } }
            let rest = String(content.dropFirst(ws))
            let commented = rest.hasPrefix(comment)
            if add {
                if rest.isEmpty || commented { continue }
                let lineStartPos = lineStart + String(content.prefix(ws)).utf8.count
                ed.sciInsertText(comment + " ", at: lineStartPos)
            } else {
                if !commented { continue }
                var removeCount = comment.count
                let after = rest.dropFirst(comment.count)
                if let f = after.first, f == " " { removeCount += 1 }
                let removeStr = String(rest.prefix(removeCount))
                let removeStart = lineStart + String(content.prefix(ws)).utf8.count
                ed.sci(SCI_SETTARGETSTART, w: removeStart)
                ed.sci(SCI_SETTARGETEND, w: removeStart + removeStr.utf8.count)
                _ = ed.sciStringLength(SCI_REPLACETARGET, "")
            }
        }
        ed.sci(SCI_ENDUNDOACTION)
        selectLines(ed, first: firstLine, last: lastLine)
        refreshStatus()
    }

    func adjustBlockComment(wrap: Bool) {
        guard let ed = currentEditor, let doc = currentDocument else { return }
        let startTok = doc.language.commentStart
        let endTok = doc.language.commentEnd
        guard !startTok.isEmpty, !endTok.isEmpty else {
            showMessage("Block comment is not defined for \(doc.language.displayName)")
            NSSound.beep()
            return
        }
        let (selStart, selEnd) = sortedSelection(ed)
        if selEnd <= selStart { NSSound.beep(); return }
        let selected = ed.text(inRange: selStart, length: selEnd - selStart)
        if wrap {
            if selected.hasPrefix(startTok) && selected.hasSuffix(endTok) { return }
            ed.sci(SCI_BEGINUNDOACTION)
            replaceSelection(ed, with: startTok + selected + endTok, select: true)
            ed.sci(SCI_ENDUNDOACTION)
        } else {
            if !(selected.hasPrefix(startTok) && selected.hasSuffix(endTok) && selected.count >= startTok.count + endTok.count) { return }
            let inner = String(selected.dropFirst(startTok.count).dropLast(endTok.count))
            ed.sci(SCI_BEGINUNDOACTION)
            replaceSelection(ed, with: inner, select: true)
            ed.sci(SCI_ENDUNDOACTION)
        }
        refreshStatus()
    }

    // MARK: - Auto-completion

    func wordCompletionAction() {
        currentEditor?.triggerAutocomplete()
    }

    func showFunctionParametersHint() {
        guard let ed = currentEditor, let doc = currentDocument else { return }
        let pos = ed.caretPosition()
        let ws = ed.sci(SCI_WORDSTARTPOSITION, w: pos, l: 1)
        let prefixLen = pos - ws
        if prefixLen <= 0 || prefixLen > 80 { NSSound.beep(); return }
        let word = ed.text(inRange: ws, length: prefixLen)
        guard !word.isEmpty else { NSSound.beep(); return }
        let entries = cfg.apiEntries(for: doc.language)
        if let entry = entries.first(where: { $0.name == word && $0.isFunction }) {
            var params: [String] = []
            for p in entry.params where !p.name.isEmpty { params.append(p.name) }
            let signature = "\(entry.retVal.isEmpty ? "" : entry.retVal + " ")\(entry.name)(\(params.joined(separator: ", ")))"
            ed.sciString(SCI_CALLTIPSHOW, w: ws, signature)
        } else if let entry = entries.first(where: { $0.name == word }) {
            ed.sciString(SCI_CALLTIPSHOW, w: ws, entry.name)
        } else {
            NSSound.beep()
        }
    }

    // MARK: - Blank / whitespace conversions

    func transformDocumentOrSelection(_ transform: (String) -> String) {
        guard let ed = currentEditor else { return }
        let (selStart, selEnd) = sortedSelection(ed)
        let input: String
        let start: Int
        let end: Int
        if selEnd > selStart {
            input = ed.text(inRange: selStart, length: selEnd - selStart)
            start = selStart
            end = selEnd
        } else {
            input = ed.text()
            start = 0
            end = ed.sci(SCI_GETLENGTH)
        }
        let output = transform(input)
        if output == input { return }
        ed.sci(SCI_BEGINUNDOACTION)
        ed.sci(SCI_SETTARGETSTART, w: start)
        ed.sci(SCI_SETTARGETEND, w: end)
        _ = ed.sciStringLength(SCI_REPLACETARGET, output)
        ed.sci(SCI_ENDUNDOACTION)
        if selEnd > selStart {
            ed.sci(SCI_SETSEL, w: start, l: start + output.utf8.count)
        }
        refreshStatus()
    }

    func eolToSpaceAction(trimFirst: Bool) {
        transformDocumentOrSelection { text in
            let lines = text.components(separatedBy: CharacterSet.newlines)
            var processed = lines
            if trimFirst {
                processed = lines.map { $0.trimmingCharacters(in: .whitespaces) }
            }
            return processed.joined(separator: " ")
        }
    }

    func tabToSpaceAction() {
        guard let doc = currentDocument else { return }
        let tabSize = max(1, Int(cfg.tabSize))
        transformDocumentOrSelection { text in
            var out = ""
            for line in text.components(separatedBy: "\n") {
                var col = 0
                for ch in line {
                    if ch == "\t" {
                        let spaces = tabSize - (col % tabSize)
                        out += String(repeating: " ", count: spaces)
                        col += spaces
                    } else {
                        out.append(ch)
                        col += 1
                    }
                }
                out += "\n"
            }
            return out.hasSuffix("\n") ? String(out.dropLast()) : out
        }
    }

    func spaceToTabAction(leading: Bool) {
        guard let doc = currentDocument else { return }
        let tabSize = max(1, Int(cfg.tabSize))
        transformDocumentOrSelection { text in
            var lines = text.components(separatedBy: "\n")
            for i in lines.indices {
                let line = lines[i]
                if leading {
                    var spaces = 0
                    for ch in line {
                        if ch == " " { spaces += 1 } else { break }
                    }
                    let tabs = spaces / tabSize
                    let rem = spaces % tabSize
                    lines[i] = String(repeating: "\t", count: tabs) + String(repeating: " ", count: rem) + String(line.dropFirst(spaces))
                } else {
                    var out = ""
                    var run = 0
                    for ch in line {
                        if ch == " " {
                            run += 1
                            if run == tabSize {
                                out.append("\t")
                                run = 0
                            }
                        } else {
                            if run > 0 { out += String(repeating: " ", count: run); run = 0 }
                            out.append(ch)
                        }
                    }
                    if run > 0 { out += String(repeating: " ", count: run) }
                    lines[i] = out
                }
            }
            return lines.joined(separator: "\n")
        }
        _ = doc
    }

    func pasteSpecialAction(_ command: String) {
        switch command {
        case "IDM_EDIT_COPY_BINARY": copyAction()
        case "IDM_EDIT_CUT_BINARY": cutAction()
        default:
            pasteAction()
        }
    }

    // MARK: - Selection actions

    func openSelectedFileAction() {
        guard let ed = currentEditor else { return }
        let (s, e) = sortedSelection(ed)
        guard e > s else { NSSound.beep(); return }
        var path = ed.text(inRange: s, length: e - s).trimmingCharacters(in: .whitespacesAndNewlines)
        if path.hasPrefix("\"") && path.hasSuffix("\"") { path = String(path.dropFirst().dropLast()) }
        if path.hasPrefix("file://"), let url = URL(string: path) { path = url.path }
        let baseDir: String
        if let docPath = currentDocument?.filePath, !docPath.isEmpty {
            baseDir = URL(fileURLWithPath: docPath).deletingLastPathComponent().path
        } else {
            baseDir = NSHomeDirectory()
        }
        if !path.hasPrefix("/") { path = baseDir + "/" + path }
        if FileManager.default.fileExists(atPath: path) {
            _ = openPath(path)
        } else {
            showMessage("File not found: \(path)")
            NSSound.beep()
        }
    }

    func openSelectedFileFolderAction() {
        guard let ed = currentEditor else { return }
        let (s, e) = sortedSelection(ed)
        guard e > s else { NSSound.beep(); return }
        let path = ed.text(inRange: s, length: e - s).trimmingCharacters(in: .whitespacesAndNewlines)
        let dir = URL(fileURLWithPath: path).deletingLastPathComponent().path
        if FileManager.default.fileExists(atPath: dir) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        } else {
            NSSound.beep()
        }
    }

    func redactSelectionAction() {
        transformSelectionText(label: "Redact Selection") { s in
            String(s.map { ch -> Character in
                if ch == "\n" || ch == "\r" { return ch }
                return "█"
            })
        }
    }

    func searchSelectionOnInternetAction() {
        guard let ed = currentEditor else { return }
        let (s, e) = sortedSelection(ed)
        var query = ""
        if e > s {
            query = ed.text(inRange: s, length: e - s)
        } else {
            let pos = ed.caretPosition()
            let ws = ed.sci(SCI_WORDSTARTPOSITION, w: pos, l: 1)
            let we = ed.sci(SCI_WORDENDPOSITION, w: pos, l: 1)
            if we > ws { query = ed.text(inRange: ws, length: we - ws) }
        }
        query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { NSSound.beep(); return }
        let encoded = AppModel.urlEncode(query)
        openURLString("https://www.google.com/search?q=\(encoded)")
    }

    // MARK: - Multi-select

    func multiSelectAll(matchCase: Bool, wholeWord: Bool) {
        guard let ed = currentEditor else { return }
        let (s, e) = sortedSelection(ed)
        if e <= s { ed.sci(SCI_MULTIPLESELECTADDNEXT) }
        var flags = 0
        if matchCase { flags |= Int(SCFIND_MATCHCASE) }
        if wholeWord { flags |= Int(SCFIND_WHOLEWORD) }
        ed.sci(SCI_SETSEARCHFLAGS, w: flags)
        ed.sci(SCI_SETTARGETSTART, w: 0)
        ed.sci(SCI_SETTARGETEND, w: ed.sci(SCI_GETLENGTH))
        ed.sci(SCI_MULTIPLESELECTADDEACH)
        refreshStatus()
    }

    func multiSelectNext(matchCase: Bool, wholeWord: Bool) {
        guard let ed = currentEditor else { return }
        var flags = 0
        if matchCase { flags |= Int(SCFIND_MATCHCASE) }
        if wholeWord { flags |= Int(SCFIND_WHOLEWORD) }
        ed.sci(SCI_SETSEARCHFLAGS, w: flags)
        ed.sci(SCI_SETTARGETSTART, w: 0)
        ed.sci(SCI_SETTARGETEND, w: ed.sci(SCI_GETLENGTH))
        ed.sci(SCI_MULTIPLESELECTADDNEXT)
        refreshStatus()
    }

    func toggleReadOnlyCurrent() {
        guard let doc = currentDocument else { return }
        doc.readOnly.toggle()
        doc.editor.sci(SCI_SETREADONLY, w: doc.readOnly ? 1 : 0)
        refreshStatus()
        showMessage(doc.readOnly ? "Document is read-only" : "Document is editable")
    }

    func setReadOnlyForAll(_ readonly: Bool) {
        for doc in documents {
            doc.readOnly = readonly
            doc.editor.sci(SCI_SETREADONLY, w: readonly ? 1 : 0)
        }
        refreshStatus()
    }

    // MARK: - Search extras

    func setFindFromSelection() {
        guard let ed = currentEditor else { return }
        let (s, e) = sortedSelection(ed)
        guard e > s else { return }
        let sel = ed.text(inRange: s, length: e - s)
        if !sel.isEmpty { findState.find = sel }
    }

    func gotoSearchResult(next: Bool) {
        guard !lastSearchResults.isEmpty else {
            showMessage("No search results")
            NSSound.beep()
            return
        }
        var idx = lastSearchResultIndex
        if next { idx = (idx + 1) % lastSearchResults.count }
        else { idx = idx <= 0 ? lastSearchResults.count - 1 : idx - 1 }
        lastSearchResultIndex = idx
        let r = lastSearchResults[idx]
        _ = open(path: r.file, line: r.line)
        currentEditor?.go(toLine: r.line, column: r.column)
        refreshStatus()
    }

    func selectMatchingBracesAction() {
        guard let ed = currentEditor else { return }
        let caret = ed.caretPosition()
        var target = -1
        var match = ed.sci(SCI_BRACEMATCH, w: caret)
        if match < 0 {
            let before = ed.sci(SCI_POSITIONBEFORE, w: caret)
            if before >= 0 {
                match = ed.sci(SCI_BRACEMATCH, w: before)
                if match >= 0 { target = before }
            }
        } else {
            target = caret
        }
        guard match >= 0 else { NSSound.beep(); return }
        let start = min(target, match) + 1
        let end = max(target, match)
        ed.sci(SCI_SETSEL, w: start, l: end)
        ed.sci(SCI_SCROLLCARET)
        refreshStatus()
    }

    // MARK: - Token mark styles

    private func indicatorForStyle(_ style: Int) -> Int {
        switch style {
        case 1: return 25
        case 2: return 24
        case 3: return 23
        case 4: return 22
        default: return 21
        }
    }

    private func indicatorForMarkerCommand(_ command: String) -> Int {
        if command.hasSuffix("1") { return 25 }
        if command.hasSuffix("2") { return 24 }
        if command.hasSuffix("3") { return 23 }
        if command.hasSuffix("4") { return 22 }
        return 21 // 5 and _DEF map to style 1 / find mark style
    }

    func markToken(style: Int, all: Bool) {
        guard let ed = currentEditor else { return }
        let indicator = indicatorForStyle(style)
        let docLen = ed.sci(SCI_GETLENGTH)
        ed.sci(SCI_SETINDICATORCURRENT, w: indicator)
        ed.sci(SCI_INDICATORCLEARRANGE, w: 0, l: docLen)
        let token: String
        let caret = ed.caretPosition()
        let (s, e) = sortedSelection(ed)
        if e > s {
            token = ed.text(inRange: s, length: e - s)
        } else {
            let ws = ed.sci(SCI_WORDSTARTPOSITION, w: caret, l: 1)
            let we = ed.sci(SCI_WORDENDPOSITION, w: caret, l: 1)
            guard we > ws else { NSSound.beep(); return }
            token = ed.text(inRange: ws, length: we - ws)
        }
        guard !token.isEmpty else { NSSound.beep(); return }
        var searchState = FindState(find: token, matchCase: true, wrap: false)
        var positions: [Int] = []
        var pos = 0
        if all {
            while pos < docLen, let r = SearchEngine.find(editor: ed, state: searchState, from: pos, to: docLen) {
                ed.sci(SCI_INDICATORFILLRANGE, w: r.location, l: r.length)
                positions.append(r.location)
                pos = r.length == 0 ? r.location + 1 : r.location + r.length
                if positions.count > 50000 { break }
            }
        } else {
            let start = s < e ? e : caret
            if let r = SearchEngine.find(editor: ed, state: searchState, from: start, to: docLen)
                ?? SearchEngine.find(editor: ed, state: searchState, from: 0, to: docLen) {
                ed.sci(SCI_INDICATORFILLRANGE, w: r.location, l: r.length)
                positions.append(r.location)
            }
        }
        markPositions[indicator] = positions
        _ = searchState
        showMessage(positions.isEmpty ? "Token not marked" : "Marked \(positions.count) occurrence(s)")
    }

    func clearMarkStyle(_ style: Int) {
        guard let ed = currentEditor else { return }
        let indicator = indicatorForStyle(style)
        ed.sci(SCI_SETINDICATORCURRENT, w: indicator)
        ed.sci(SCI_INDICATORCLEARRANGE, w: 0, l: ed.sci(SCI_GETLENGTH))
        markPositions[indicator] = []
    }

    func clearAllMarkStyles() {
        guard let ed = currentEditor else { return }
        for ind in [21, 22, 23, 24, 25, 31] {
            ed.sci(SCI_SETINDICATORCURRENT, w: ind)
            ed.sci(SCI_INDICATORCLEARRANGE, w: 0, l: ed.sci(SCI_GETLENGTH))
            markPositions[ind] = []
        }
        showMessage("All styles cleared")
    }

    func jumpMark(next: Bool, marker: String) {
        guard let ed = currentEditor else { return }
        let indicator = marker.hasSuffix("_DEF") ? 31 : indicatorForMarkerCommand(marker)
        let positions = markPositions[indicator] ?? []
        guard !positions.isEmpty else { NSSound.beep(); return }
        let caret = ed.caretPosition()
        var target: Int?
        if next {
            target = positions.first(where: { $0 > caret }) ?? positions.first
        } else {
            target = positions.last(where: { $0 < caret }) ?? positions.last
        }
        if let t = target {
            let line = ed.sci(SCI_LINEFROMPOSITION, w: t)
            ed.sci(SCI_ENSUREVISIBLEENFORCEPOLICY, w: line)
            ed.sci(SCI_GOTOPOS, w: t)
            ed.sci(SCI_SCROLLCARET)
            refreshStatus()
        }
    }

    // MARK: - Bookmark line operations

    private func bookmarkLineNumbers(_ ed: NppEditor) -> [Int] {
        let lineCount = Int(ed.lineCount())
        var result: [Int] = []
        for line in 0..<lineCount {
            if (ed.sci(SCI_MARKERGET, w: line) & (1 << 20)) != 0 { result.append(line) }
        }
        return result
    }

    func bookmarkedLinesAction(_ action: BookmarkLineAction) {
        guard let ed = currentEditor, let doc = currentDocument else { return }
        let eol = eolString(doc.eolMode)
        let lineCount = Int(ed.lineCount())
        let marked = bookmarkLineNumbers(ed)
        switch action {
        case .copy:
            let text = marked.map { lineText(ed, $0) }.joined(separator: eol)
            copyToClipboard(text)
            showMessage("Copied \(marked.count) bookmarked line(s)")
        case .cut:
            let text = marked.map { lineText(ed, $0) }.joined(separator: eol)
            copyToClipboard(text)
            deleteLines(marked)
            showMessage("Cut \(marked.count) bookmarked line(s)")
        case .delete:
            deleteLines(marked)
            showMessage("Removed \(marked.count) bookmarked line(s)")
        case .deleteUnmarked:
            let markedSet = Set(marked)
            let kept = (0..<lineCount).filter { !markedSet.contains($0) }.map { lineText(ed, $0) }
            replaceWholeDocument(kept.joined(separator: eol) + (kept.isEmpty ? "" : eol))
            showMessage("Removed \(lineCount - kept.count) non-bookmarked line(s)")
        case .pasteReplace:
            guard let clip = NSPasteboard.general.string(forType: .string) else { NSSound.beep(); return }
            let newLines = clip.components(separatedBy: CharacterSet.newlines)
            ed.sci(SCI_BEGINUNDOACTION)
            for (i, line) in marked.enumerated().reversed() {
                let replacement = i < newLines.count ? newLines[i] : ""
                let lineStart = ed.sci(SCI_POSITIONFROMLINE, w: line)
                let lineEnd = ed.sci(SCI_GETLINEENDPOSITION, w: line)
                ed.sci(SCI_SETTARGETSTART, w: lineStart)
                ed.sci(SCI_SETTARGETEND, w: lineEnd)
                _ = ed.sciStringLength(SCI_REPLACETARGET, replacement)
            }
            ed.sci(SCI_ENDUNDOACTION)
            refreshStatus()
        }
    }

    private func deleteLines(_ lines: [Int]) {
        guard let ed = currentEditor, !lines.isEmpty else { return }
        let sorted = lines.sorted(by: >)
        let lineCount = Int(ed.lineCount())
        ed.sci(SCI_BEGINUNDOACTION)
        for line in sorted where line >= 0 && line < lineCount {
            let start = ed.sci(SCI_POSITIONFROMLINE, w: line)
            let end: Int
            if line + 1 < lineCount {
                end = ed.sci(SCI_POSITIONFROMLINE, w: line + 1)
            } else {
                end = ed.sci(SCI_GETLINEENDPOSITION, w: line)
            }
            ed.sci(SCI_SETTARGETSTART, w: start)
            ed.sci(SCI_SETTARGETEND, w: end)
            _ = ed.sciStringLength(SCI_REPLACETARGET, "")
        }
        ed.sci(SCI_ENDUNDOACTION)
        refreshStatus()
    }

    private func replaceWholeDocument(_ text: String) {
        guard let ed = currentEditor else { return }
        ed.sci(SCI_BEGINUNDOACTION)
        ed.sci(SCI_SETTARGETSTART, w: 0)
        ed.sci(SCI_SETTARGETEND, w: ed.sci(SCI_GETLENGTH))
        _ = ed.sciStringLength(SCI_REPLACETARGET, text)
        ed.sci(SCI_ENDUNDOACTION)
        refreshStatus()
    }

    func invertBookmarksAction() {
        guard let ed = currentEditor else { return }
        let lineCount = Int(ed.lineCount())
        for line in 0..<lineCount {
            let has = (ed.sci(SCI_MARKERGET, w: line) & (1 << 20)) != 0
            if has { ed.sci(SCI_MARKERDELETE, w: line, l: 20) }
            else { ed.sci(SCI_MARKERADD, w: line, l: 20) }
        }
        showMessage("Bookmarks inverted")
    }

    // MARK: - Folding / panels / view extras

    func foldAll(expand: Bool) {
        currentEditor?.sci(SCI_FOLDALL, w: expand ? Int(SC_FOLDACTION_EXPAND) : Int(SC_FOLDACTION_CONTRACT))
    }

    func foldCurrentLine() {
        guard let ed = currentEditor else { return }
        let line = ed.sci(SCI_LINEFROMPOSITION, w: ed.caretPosition())
        ed.sci(SCI_TOGGLEFOLD, w: line)
    }

    func unfoldCurrentLine() {
        foldCurrentLine()
    }

    func foldToLevel(command: String, expand: Bool) {
        guard let ed = currentEditor else { return }
        let digits = command.suffix(1)
        guard let level = Int(digits) else { return }
        // Expand everything first, then contract lines whose fold level >= target.
        ed.sci(SCI_FOLDALL, w: Int(SC_FOLDACTION_EXPAND))
        if expand {
            return
        }
        let lineCount = Int(ed.lineCount())
        for line in stride(from: lineCount - 1, through: 0, by: -1) {
            let lvl = ed.sci(SCI_GETFOLDLEVEL, w: line)
            if (lvl & Int(SC_FOLDLEVELHEADERFLAG)) != 0 && (lvl & Int(SC_FOLDLEVELNUMBERMASK)) >= level {
                ed.sci(SCI_FOLDLINE, w: line, l: Int(SC_FOLDACTION_CONTRACT))
            }
        }
    }

    func togglePanel(_ kind: SidePanelKind) {
        if activePanel == kind {
            activePanel = nil
        } else {
            activePanel = kind
        }
    }

    func selectTabNumber(_ number: Int) {
        let index = number - 1
        if index >= 0 && index < documents.count {
            selectDocument(at: index)
        }
    }

    func moveTab(delta: Int) {
        let from = selectedIndex
        let to = from + delta
        guard from >= 0, from < documents.count, to >= 0, to < documents.count else { return }
        documents.swapAt(from, to)
        selectedIndex = to
        refreshStatus()
    }

    func showSummaryAction() {
        guard let doc = currentDocument else { return }
        let text = doc.editor.text()
        let chars = text.count
        let words = text.split { $0.isWhitespace || $0.isNewline }.count
        let lines = doc.editor.lineCount()
        let path = doc.filePath ?? doc.displayTitle()
        let msg = """
        File: \(path)
        Language: \(doc.language.longName)
        Encoding: \(doc.encoding)
        EOL: \(eolName(doc.eolMode))
        Length (bytes): \(doc.editor.sci(SCI_GETLENGTH))
        Lines: \(lines)
        Words: \(words)
        Characters: \(chars)
        """
        let alert = NSAlert()
        alert.messageText = "Summary"
        alert.informativeText = msg
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    // MARK: - Macro extras

    func startMacroRecordingAction() {
        guard let ed = currentEditor else { return }
        ed.startMacroRecording()
        showMessage("Recording macro...")
    }

    func stopMacroRecordingAction() {
        guard let ed = currentEditor else { return }
        ed.stopMacroRecording()
        showMessage("Macro recording stopped (\(ed.macroActionCount()) actions)")
    }

    func saveCurrentMacroAction() {
        guard let ed = currentEditor else { return }
        let alert = NSAlert()
        alert.messageText = "Save Current Recorded Macro"
        alert.informativeText = "Macro name:"
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = "macro_\(Int(Date().timeIntervalSince1970))"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        var name = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { name = "macro" }
        name = name.replacingOccurrences(of: "/", with: "_")
        let dir = AppPaths.supportDirectory.appendingPathComponent("macros", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let path = dir.appendingPathComponent(name + ".json").path
        if ed.saveMacro(toPath: path) {
            showMessage("Macro saved: \(name).json")
        } else {
            presentError("Could not save macro.", title: "Save Macro")
        }
    }

    func runMacroMultipleTimesAction() {
        guard let ed = currentEditor, ed.macroActionCount() > 0 else { NSSound.beep(); return }
        let alert = NSAlert()
        alert.messageText = "Run a Macro Multiple Times"
        alert.informativeText = "Number of times to run:"
        alert.addButton(withTitle: "Run")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 120, height: 24))
        field.stringValue = "1"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let count = max(1, min(100000, Int(field.stringValue.trimmingCharacters(in: .whitespaces)) ?? 1))
        ed.playMacroRepeated(count)
        refreshStatus()
        showMessage("Macro played \(count) time(s)")
    }

    // MARK: - Window sorting

    func sortDocuments(_ mode: DocumentSortMode) {
        guard documents.count > 1 else { return }
        let current = currentDocument
        let fm = FileManager.default
        func size(_ doc: NppDocument) -> Int {
            if let p = doc.filePath, let attrs = try? fm.attributesOfItem(atPath: p), let n = attrs[.size] as? NSNumber { return n.intValue }
            return doc.editor.textLength()
        }
        func mod(_ doc: NppDocument) -> Date { doc.fileModificationDate ?? Date.distantPast }
        let sorted = documents.sorted { a, b in
            switch mode {
            case .nameAscending: return a.displayTitle().localizedCaseInsensitiveCompare(b.displayTitle()) == .orderedAscending
            case .nameDescending: return a.displayTitle().localizedCaseInsensitiveCompare(b.displayTitle()) == .orderedDescending
            case .pathAscending: return (a.filePath ?? a.displayTitle()).localizedCaseInsensitiveCompare(b.filePath ?? b.displayTitle()) == .orderedAscending
            case .pathDescending: return (a.filePath ?? a.displayTitle()).localizedCaseInsensitiveCompare(b.filePath ?? b.displayTitle()) == .orderedDescending
            case .typeAscending: return a.language.displayName.localizedCaseInsensitiveCompare(b.language.displayName) == .orderedAscending
            case .typeDescending: return a.language.displayName.localizedCaseInsensitiveCompare(b.language.displayName) == .orderedDescending
            case .sizeAscending: return size(a) < size(b)
            case .sizeDescending: return size(a) > size(b)
            case .modifiedAscending: return mod(a) < mod(b)
            case .modifiedDescending: return mod(a) > mod(b)
            }
        }
        documents = sorted
        selectedIndex = current.flatMap { c in documents.firstIndex(where: { $0 === c }) } ?? 0
        refreshStatus()
        focusCurrentEditor()
    }

    // MARK: - Tools / hashes

    private func digestHex(_ data: Data, kind: String) -> String {
        let bytes: [UInt8]
        switch kind {
        case "MD5": bytes = Array(Insecure.MD5.hash(data: data))
        case "SHA-1": bytes = Array(Insecure.SHA1.hash(data: data))
        case "SHA-512": bytes = Array(SHA512.hash(data: data))
        default: bytes = Array(SHA256.hash(data: data))
        }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    func runHashOnDocument(kind: String) {
        guard let ed = currentEditor else { return }
        let (s, e) = sortedSelection(ed)
        let input = e > s ? ed.text(inRange: s, length: e - s) : ed.text()
        let hex = digestHex(Data(input.utf8), kind: kind)
        copyToClipboard(hex)
        let alert = NSAlert()
        alert.messageText = "\(kind) hash of document"
        alert.informativeText = "\(hex)\n\n(copied to clipboard)"
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    func runHashOnSelectionIntoClipboard(kind: String) {
        guard let ed = currentEditor else { return }
        let (s, e) = sortedSelection(ed)
        let input = e > s ? ed.text(inRange: s, length: e - s) : ed.text()
        let hex = digestHex(Data(input.utf8), kind: kind)
        copyToClipboard(hex)
        showMessage("\(kind): \(hex)")
    }

    func runHashFromFiles(kind: String) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK {
            var lines: [String] = []
            for url in panel.urls {
                if let data = try? Data(contentsOf: url) {
                    lines.append("\(digestHex(data, kind: kind))  \(url.path)")
                }
            }
            let alert = NSAlert()
            alert.messageText = "\(kind) hash from file(s)"
            alert.informativeText = lines.joined(separator: "\n")
            alert.addButton(withTitle: "OK")
            alert.runModal()
        }
    }

    // MARK: - Settings extras

    func importPluginAction() {
#if MAS_BUILD
        showMessage("External plugins are not available in the App Store version")
#else
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK {
            for url in panel.urls {
                let dest = AppPaths.userPluginsDirectory.appendingPathComponent(url.lastPathComponent)
                try? FileManager.default.removeItem(at: dest)
                do {
                    try FileManager.default.copyItem(at: url, to: dest)
                    showMessage("Imported plugin: \(url.lastPathComponent)")
                } catch {
                    presentError("Could not import plugin: \(error.localizedDescription)", title: "Import Plugin")
                }
            }
            pluginsLoadedFlag = false
            pluginGroups = []
            loadPluginsIfNeeded()
        }
#endif
    }

    func importThemeAction() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.xml]
        if panel.runModal() == .OK {
            for url in panel.urls {
                let dest = AppPaths.userThemesDirectory.appendingPathComponent(url.lastPathComponent)
                try? FileManager.default.removeItem(at: dest)
                try? FileManager.default.copyItem(at: url, to: dest)
            }
            showMessage("Imported style theme(s). Restart to load them.")
        }
    }

    func showUserDefinedLanguages() {
        let udls = cfg.userLanguages
        var lines: [String] = []
        for udl in udls {
            let name = udl["name"] as? String ?? ""
            let ext = udl["ext"] as? String ?? ""
            lines.append("• \(name)  (ext: \(ext))")
        }
        let alert = NSAlert()
        alert.messageText = "User Defined Languages"
        alert.informativeText = lines.isEmpty ? "No user defined languages found." :
            "Installed UDLs:\n" + lines.joined(separator: "\n") + "\n\nMarkdown files are also highlighted natively via the built-in Markdown lexer."
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    func openUserDefinedLanguagesFolder() {
        if let res = Bundle.main.resourceURL {
            let dir = res.appendingPathComponent("userDefineLangs")
            if FileManager.default.fileExists(atPath: dir.path) {
                NSWorkspace.shared.open(dir)
                return
            }
        }
        NSWorkspace.shared.open(AppPaths.supportDirectory)
    }

    // MARK: - Help extras

    func showCommandLineArgumentsAction() {
        let alert = NSAlert()
        alert.messageText = "Command Line Arguments"
        alert.informativeText = CommandLine.arguments.joined(separator: "\n")
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    func showDebugInfoAction() {
        let info = """
        \(appDisplayName) for macOS (SwiftUI)
        Version: \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?")
        Bundle: \(Bundle.main.bundlePath)
        Languages: \(cfg.languages.count)
        Themes: \(cfg.themeNames.count)
        Encodings: \(cfg.encodingNames().count)
        Plugins loaded: \(pluginGroups.count)
        Engine: Scintilla + Lexilla (original Notepad++ libraries)
        """
        let alert = NSAlert()
        alert.messageText = "Debug Info"
        alert.informativeText = info
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
