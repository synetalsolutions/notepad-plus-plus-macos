import SwiftUI
import AppKit

extension AppModel {

    // MARK: View toggles

    func toggleAlwaysOnTopAction() {
        cfg.alwaysOnTop.toggle()
        applyPreferencesToAll()
    }

    func toggleWordWrapAction() {
        cfg.wordWrap.toggle()
        applyPreferencesToAll()
        showMessage(cfg.wordWrap ? "Word wrap enabled" : "Word wrap disabled")
    }

    func toggleLineNumbersAction() {
        cfg.showLineNumbers.toggle()
        applyPreferencesToAll()
    }

    func toggleSymbolMarginAction() {
        cfg.showSymbolMargin.toggle()
        applyPreferencesToAll()
    }

    func toggleWhitespaceAction() {
        cfg.showWhitespace.toggle()
        applyPreferencesToAll()
    }

    func toggleEOLAction() {
        cfg.showEOL.toggle()
        applyPreferencesToAll()
    }

    func toggleShowAllCharsAction() {
        let on = !(cfg.showWhitespace && cfg.showEOL)
        cfg.showWhitespace = on
        cfg.showEOL = on
        applyPreferencesToAll()
    }

    func zoomInAction() {
        guard let ed = currentEditor else { return }
        ed.setZoom(ed.zoom() + 1)
        showMessage("Zoom: \(100 + ed.zoom() * 10)%")
    }

    func zoomOutAction() {
        guard let ed = currentEditor else { return }
        ed.setZoom(ed.zoom() - 1)
        showMessage("Zoom: \(100 + ed.zoom() * 10)%")
    }

    func zoomResetAction() {
        guard let ed = currentEditor else { return }
        ed.setZoom(0)
        showMessage("Zoom: 100%")
    }

    func showAutocompleteAction() {
        currentEditor?.triggerAutocomplete()
    }

    func toggleFullScreenAction() {
        NSApp.keyWindow?.toggleFullScreen(nil)
    }

    // MARK: Column editor

    func columnEditorAction() {
        guard let ed = currentEditor else { return }
        let alert = NSAlert()
        alert.messageText = "Column Editor"
        alert.informativeText = "Text is inserted at the caret column on every selected line (or the current line)."
        alert.addButton(withTitle: "Insert")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.placeholderString = "Text to insert"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let text = field.stringValue
        guard !text.isEmpty else { NSSound.beep(); return }

        let (selStart, selEnd) = sortedSelection(ed)
        let startLine = ed.sci(SCI_LINEFROMPOSITION, w: selStart)
        var endLine = ed.sci(SCI_LINEFROMPOSITION, w: selEnd)
        let lines = Int(ed.lineCount())
        if endLine >= lines { endLine = lines - 1 }
        if selEnd > selStart && endLine > startLine {
            let endLineStart = ed.sci(SCI_POSITIONFROMLINE, w: endLine)
            if selEnd == endLineStart { endLine -= 1 }
        }
        let startLineStart = ed.sci(SCI_POSITIONFROMLINE, w: startLine)
        var column = ed.sci(SCI_COUNTCHARACTERS, w: startLineStart, l: selStart)
        if column < 0 { column = 0 }
        ed.sci(SCI_BEGINUNDOACTION)
        if endLine >= startLine {
            for line in stride(from: endLine, through: startLine, by: -1) {
                let pos = ed.sci(SCI_FINDCOLUMN, w: line, l: column)
                ed.sciInsertText(text, at: pos)
            }
        }
        ed.sci(SCI_ENDUNDOACTION)
        refreshStatus()
    }

    // MARK: Run command

    func expandRunVariables(_ command: String) -> String {
        let doc = currentDocument
        let ed = currentEditor
        let fullPath = doc?.filePath ?? ""
        let dir = fullPath.isEmpty ? NSHomeDirectory() : URL(fileURLWithPath: fullPath).deletingLastPathComponent().path
        let fileName: String
        if let path = doc?.filePath, !path.isEmpty {
            fileName = URL(fileURLWithPath: path).lastPathComponent
        } else {
            fileName = doc?.displayTitle() ?? ""
        }
        let namePart = (fileName as NSString).deletingPathExtension
        let extPart = (fileName as NSString).pathExtension
        var word = ""
        if let ed = ed {
            let (start, end) = sortedSelection(ed)
            if end > start && end - start <= 512 {
                word = ed.text(inRange: start, length: end - start)
            } else {
                let pos = ed.caretPosition()
                let ws = ed.sci(SCI_WORDSTARTPOSITION, w: pos, l: 1)
                let we = ed.sci(SCI_WORDENDPOSITION, w: pos, l: 1)
                if we > ws { word = ed.text(inRange: ws, length: we - ws) }
            }
        }
        let vars: [String: String] = [
            "$(FULL_CURRENT_PATH)": fullPath,
            "$(CURRENT_DIRECTORY)": dir,
            "$(FILE_NAME)": fileName,
            "$(NAME_PART)": namePart,
            "$(EXT_PART)": extPart,
            "$(CURRENT_WORD)": word,
            "$(CURRENT_LINE)": "\(ed?.currentLine() ?? 1)",
            "$(CURRENT_COLUMN)": "\(ed?.currentColumn() ?? 1)",
            "$(NPP_DIRECTORY)": Bundle.main.bundlePath,
        ]
        var result = command
        for (key, value) in vars {
            result = result.replacingOccurrences(of: key, with: value)
        }
        return result
    }

    func runCommandAction() {
#if MAS_BUILD
        showMessage("Run command is not available in the App Store version")
        return
#else
        let defaults = UserDefaults.standard
        let alert = NSAlert()
        alert.messageText = "Run"
        alert.informativeText = "Enter a command to execute with /bin/sh. Variables: $(FULL_CURRENT_PATH), $(CURRENT_DIRECTORY), $(FILE_NAME), $(NAME_PART), $(EXT_PART), $(CURRENT_WORD), $(CURRENT_LINE), $(CURRENT_COLUMN), $(NPP_DIRECTORY)"
        alert.addButton(withTitle: "Run")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 460, height: 24))
        field.placeholderString = "e.g. open -a Terminal $(CURRENT_DIRECTORY)"
        field.stringValue = defaults.string(forKey: "LastRunCommand") ?? ""
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let command = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !command.isEmpty else { return }
        defaults.set(command, forKey: "LastRunCommand")
        let expanded = expandRunVariables(command)

        let doc = currentDocument
        let dir: String
        if let path = doc?.filePath, !path.isEmpty {
            dir = URL(fileURLWithPath: path).deletingLastPathComponent().path
        } else {
            dir = NSHomeDirectory()
        }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", expanded]
        if FileManager.default.fileExists(atPath: dir) {
            task.currentDirectoryURL = URL(fileURLWithPath: dir)
        }
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = pipe
        task.standardInput = FileHandle.nullDevice
        do {
            try task.run()
        } catch {
            presentError("Could not run command: \(error.localizedDescription)\n\(expanded)", title: "Run failed")
            return
        }
        let outData = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        let status = task.terminationStatus
        var output = String(data: outData, encoding: .utf8) ?? String(data: outData, encoding: .isoLatin1) ?? ""
        if output.isEmpty { output = "(no output)" }
        if output.count > 200000 {
            output = String(output.prefix(200000)) + "\n... (output truncated)"
        }

        let result = NSAlert()
        result.messageText = "Run - exit status \(status)"
        result.informativeText = expanded
        result.addButton(withTitle: "OK")
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 560, height: 260))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        let textView = NSTextView(frame: scroll.bounds)
        textView.isEditable = false
        textView.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        textView.string = output
        textView.autoresizingMask = [.width]
        scroll.documentView = textView
        result.accessoryView = scroll
        result.runModal()
        showMessage("Command finished with exit status \(status)")
#endif
    }

    // MARK: About / help

    func openURLString(_ string: String) {
        if let url = URL(string: string) {
            NSWorkspace.shared.open(url)
        }
    }

    func showAboutAction() {
        let alert = NSAlert()
        alert.messageText = "\(appDisplayName) for macOS (SwiftUI)"
        alert.informativeText = """
        A native SwiftUI macOS port of Notepad++.

        Powered by the original Scintilla (Cocoa backend) and Lexilla engines, using Notepad++'s \
        own language definitions, style model, themes and API files. The UI is built with SwiftUI \
        (App, WindowGroup, Commands, sheets, ObservableObject state).

        Supports 90+ languages, encoding conversion, Find/Replace & Find in Files, bookmarks, \
        macros, native plugins and more.

        Licensed under the GNU General Public License v3.
        """
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    func openHomePageAction() { openURLString("https://notepad-plus-plus.org/") }
    func openProjectPageAction() { openURLString("https://github.com/notepad-plus-plus/notepad-plus-plus") }
    func openUserManualAction() { openURLString("https://npp-user-manual.org/") }
    func openIssueTrackerAction() { openURLString("https://github.com/notepad-plus-plus/notepad-plus-plus/issues") }
}
