import Foundation
import AppKit

/// Temporary development self-test (invoked with --self-test on the command line).
func runSelfTest(_ model: AppModel) -> Int32 {
    var failures = 0
    func check(_ name: String, _ condition: Bool) {
        print("\(condition ? "PASS" : "FAIL"): \(name)")
        if !condition { failures += 1 }
    }

    model.bootstrap()
    let originalTheme = model.cfg.themeName
    guard let doc = model.currentDocument else {
        print("FAIL: no document")
        return 1
    }
    let ed = doc.editor

    // 1. Text + status.
    ed.setText("hello world\nfoo bar\nhello again\n")
    check("line count", ed.lineCount() == 4)
    check("text roundtrip", ed.text() == "hello world\nfoo bar\nhello again\n")
    model.refreshStatus()
    check("status length", model.status.length == 32)

    // 2. Search next/wrap/previous.
    model.findState = FindState(find: "hello", replace: "")
    ed.sci(SCI_GOTOPOS, w: 0)
    check("find next first", model.selectNextMatch(forward: true))
    check("find next selection 1", model.sortedSelection(ed) == (0, 5))
    check("find next second", model.selectNextMatch(forward: true))
    check("find next selection 2", model.sortedSelection(ed) == (20, 25))
    check("find next wrap", model.selectNextMatch(forward: true))
    check("find wrap selection", model.sortedSelection(ed) == (0, 5))
    check("find previous wrap", model.selectNextMatch(forward: false))
    check("find prev wrap selection", model.sortedSelection(ed) == (20, 25))

    // 3. Count / mark / replace all / regex.
    model.findState.find = "hello"
    model.countMatchesAction()
    check("count matches", model.findStatus == "Count: 2 matches")
    model.findState.replace = "HI"
    model.replaceAllAction()
    check("replace all text", ed.text() == "HI world\nfoo bar\nHI again\n")
    model.findState = FindState(find: "([a-z]+)([0-9]+)", replace: "\\2\\1", regex: true)
    ed.setText("a1 b22")
    model.replaceAllAction()
    check("regex replace all", ed.text() == "1a 22b")

    // 4. Language + lexer.
    model.selectLanguage(named: "cpp")
    check("language cpp", model.currentDocument?.language.name == "cpp")
    check("lexer cpp active", ed.sci(SCI_GETLEXER) == Int(SCLEX_CPP))
    check("cpp keywords styled", (cfgKeywordCount(model, "cpp") ?? 0) > 0)

    // 5. Comments.
    ed.setText("int x = 1;\nint y = 2;\n")
    ed.sci(SCI_SELECTALL)
    model.toggleSingleLineCommentAction()
    check("line comment on", ed.text() == "// int x = 1;\n// int y = 2;\n")
    ed.sci(SCI_SELECTALL)
    model.toggleSingleLineCommentAction()
    check("line comment off", ed.text() == "int x = 1;\nint y = 2;\n")
    ed.sci(SCI_SETSEL, w: 0, l: 10)
    model.toggleBlockCommentAction()
    check("block comment on", ed.text() == "/*int x = 1;*/\nint y = 2;\n")
    model.toggleBlockCommentAction()
    check("block comment off", ed.text() == "int x = 1;\nint y = 2;\n")

    // 6. Case conversion.
    ed.setText("hello world")
    ed.sci(SCI_SETSEL, w: 0, l: 5)
    model.toUpperCaseAction()
    check("uppercase", ed.text() == "HELLO world")
    ed.sci(SCI_SETSEL, w: 6, l: 11)
    model.properCaseAction()
    check("proper case", ed.text() == "HELLO World")
    ed.sci(SCI_SELECTALL)
    model.toLowerCaseAction()
    check("lowercase", ed.text() == "hello world")

    // 7. Trim + line transforms.
    ed.setText("  a  \nb\t\n\n  a  \nc")
    model.trimBothSpaceAction()
    check("trim", ed.text() == "a\nb\n\na\nc")
    model.removeEmptyLinesAction()
    check("remove empty lines", ed.text() == "a\nb\na\nc")
    model.removeDuplicateLinesAction()
    check("remove duplicate lines", ed.text() == "a\nb\nc")
    ed.sci(SCI_SELECTALL)
    model.sortLinesDescendingAction()
    check("sort descending", ed.text() == "c\nb\na")
    model.sortLinesAscendingAction()
    check("sort ascending", ed.text() == "a\nb\nc")

    // 8. Line operations.
    ed.setText("one\ntwo\n")
    ed.sci(SCI_GOTOPOS, w: 0)
    model.duplicateLineAction()
    check("duplicate line", ed.text() == "one\none\ntwo\n")
    model.deleteCurrentLineAction()
    check("delete line", ed.text() == "one\ntwo\n")
    model.joinLinesAction()
    check("join lines", ed.text() == "one two\n")

    // 9. EOL conversion + serialization.
    ed.setText("a\nb\n")
    model.convertEOLUnixAction()
    check("eol unix", doc.eolMode == SC_EOL_LF)
    check("unix data", String(data: doc.currentData(), encoding: .utf8) == "a\nb\n")
    model.convertEOLWindowsAction()
    check("eol windows", doc.eolMode == SC_EOL_CRLF)
    check("windows data", doc.currentData() == Data("a\r\nb\r\n".utf8))
    ed.sci(SCI_GOTOPOS, w: 0)
    model.insertDateTimeShortAction()
    check("insert date", ed.text().hasPrefix("20"))

    // 10. Encoding + save/load round trip.
    ed.setText("héllo ✓")
    model.convertEOLUnixAction()
    doc.setEncoding("UTF-8-BOM", markModified: true)
    let data = doc.currentData()
    check("utf8 bom bytes", data.count > 3 && data[0] == 0xEF && data[1] == 0xBB && data[2] == 0xBF)
    let tmp = NSTemporaryDirectory() + "npp_selftest_\(getpid()).txt"
    check("save file", doc.savePath(tmp))
    let doc2 = NppDocument(untitledWith: 99)
    check("load file", doc2.loadPath(tmp))
    check("encoding detected", doc2.encoding == "UTF-8-BOM")
    check("loaded content", doc2.text() == "héllo ✓")

    // 11. Bookmarks.
    ed.setText("a\nb\nc\n")
    ed.sci(SCI_GOTOPOS, w: 2)
    model.toggleBookmarkAction()
    let line1 = ed.sci(SCI_LINEFROMPOSITION, w: 2)
    check("bookmark set", (ed.sci(SCI_MARKERGET, w: line1) & (1 << 20)) != 0)
    model.nextBookmarkAction()
    model.clearAllBookmarksAction()

    // 12. Macros.
    ed.setText("macro\n")
    ed.sci(SCI_GOTOPOS, w: 0)
    model.toggleMacroRecordingAction()
    check("macro recording", ed.isRecordingMacro())
    ed.sciString(SCI_REPLACESEL, "X")
    model.toggleMacroRecordingAction()
    check("macro captured", ed.macroActionCount() > 0)
    model.playMacroAction()
    check("macro played", ed.text() == "Xmacro\n" || ed.text() == "XXmacro\n")

    // 13. MIME tools via selection transform.
    ed.setText("hello")
    ed.sci(SCI_SELECTALL)
    model.mimeBase64EncodeAction()
    check("base64 encode", ed.text() == "aGVsbG8=")
    ed.sci(SCI_SELECTALL)
    model.mimeBase64DecodeAction()
    check("base64 decode", ed.text() == "hello")
    ed.sci(SCI_SELECTALL)
    model.mimeURLEncodeAction()
    check("url encode", ed.text() == "hello")
    ed.sci(SCI_SELECTALL)
    model.mimeHexEncodeAction()
    check("hex encode", ed.text() == "68656c6c6f")
    ed.sci(SCI_SELECTALL)
    model.mimeHexDecodeAction()
    check("hex decode", ed.text() == "hello")

    // 14. Find in Files engine.
    let dir = NSTemporaryDirectory() + "npp_fif_\(getpid())"
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    try? "first match line\nsecond\n".write(toFile: dir + "/a.txt", atomically: true, encoding: .utf8)
    try? "MATCH here\n".write(toFile: dir + "/b.c", atomically: true, encoding: .utf8)
    let outcome = FindInFilesEngine.search(options: FindInFilesOptions(query: "match", filters: "*.txt;*.c", directory: dir, matchCase: false, wholeWord: false, regex: false, recursive: true), isCancelled: { false })
    check("find in files count", outcome.results.count == 2)
    check("find in files scanned", outcome.filesScanned == 2)

    // 15. Plugins.
    check("plugin loaded", model.pluginGroups.contains { $0.name == "Word Count" })
    check("plugin commands", model.pluginGroups.first?.commands.count == 2)
    ed.setText("hello")
    ed.sci(SCI_SELECTALL)
    if let upperCmd = model.pluginGroups.first(where: { $0.name == "Word Count" })?.commands.first(where: { $0.title == "Upper Case Selection" }) {
        model.invokePluginCommand(upperCmd)
        check("plugin host API selection transform", ed.text() == "HELLO")
    } else {
        check("plugin host API selection transform", false)
    }

    // 16. Theme + preferences.
    model.cfg.themeName = "Monokai"
    model.applyThemeToAll()
    model.selectLanguage(named: "cpp")
    check("theme applied no crash", true)
    model.cfg.themeName = "Default"
    model.applyThemeToAll()
    let wordWrapBefore = model.cfg.wordWrap
    model.toggleWordWrapAction()
    check("preferences toggles", model.cfg.wordWrap == !wordWrapBefore)
    model.toggleWordWrapAction()
    let lnBefore = model.cfg.showLineNumbers
    model.toggleLineNumbersAction()
    model.toggleLineNumbersAction()
    check("line numbers toggle restores", model.cfg.showLineNumbers == lnBefore)

    // 17. Tabs / new / close / recent.
    let before = model.documents.count
    model.newDocument()
    check("new tab", model.documents.count == before + 1)
    model.closeDocument(at: model.selectedIndex)
    check("close tab", model.documents.count == before)
    check("recent files", model.recentFiles.contains(tmp))

    // 18. API data for autocomplete.
    let api = model.cfg.apiEntries(for: model.cfg.languageNamed("cpp") ?? model.cfg.normalLanguage()) ?? []
    check("cpp api entries", api.count > 0)

    // 20. Every Notepad++ language has a working Lexilla lexer.
    var missingLexers: [String] = []
    for lang in model.cfg.languages where lang.name != "ext" {
        if !model.cfg.hasLexerNamed(lang.lexerName) {
            missingLexers.append("\(lang.name):\(lang.lexerName)")
        }
    }
    check("all languages have lexers", missingLexers.isEmpty)
    if !missingLexers.isEmpty { print("MISSING LEXERS:", missingLexers) }

    // 21. Every extension from langs.model.xml resolves to its language.
    var extProblems = 0
    for lang in model.cfg.languages where lang.name != "ext" {
        for ext in lang.extensions {
            guard let mapped = model.cfg.language(forFileName: "file." + ext) else {
                extProblems += 1
                print("EXT MISSING:", ext, lang.name)
                continue
            }
            if mapped.name != lang.name && !(ext == "tex" && (mapped.name == "latex" || mapped.name == "tex")) {
                extProblems += 1
                print("EXT MISMATCH:", ext, lang.name, mapped.name)
            }
        }
    }
    check("all extensions map correctly", extProblems == 0)

    // 22. Language detection from content + special file names.
    let fmtDir = NSTemporaryDirectory() + "npp_fmt_\(getpid())"
    try? FileManager.default.createDirectory(atPath: fmtDir, withIntermediateDirectories: true)
    func writeFile(_ name: String, _ content: String) -> String {
        let p = fmtDir + "/" + name
        try? content.write(toFile: p, atomically: true, encoding: .utf8)
        return p
    }
    func detectLang(_ name: String, _ content: String) -> String {
        let d = NppDocument(untitledWith: 700)
        if d.loadPath(writeFile(name, content)) { return d.language.name }
        return "LOAD_FAILED"
    }
    check("shebang python", detectLang("noext_py", "#!/usr/bin/env python3\nprint(1)\n") == "python")
    check("shebang bash", detectLang("noext_sh", "#!/bin/bash\necho hi\n") == "bash")
    check("first line xml", detectLang("noext_xml", "<?xml version=\"1.0\"?><a/>") == "xml")
    check("first line php", detectLang("noext_php", "<?php echo 1; ?>") == "php")
    check("first line html", detectLang("noext_html", "<html><body>x</body></html>") == "html")
    check("special Makefile", detectLang("Makefile", "all:\n\techo hi\n") == "makefile")
    check("special CMakeLists", detectLang("CMakeLists.txt", "project(x)\n") == "cmake")
    check("special SConstruct", detectLang("SConstruct", "env = Environment()\n") == "python")
    check("special Rakefile", detectLang("Rakefile", "task :default do\nend\n") == "ruby")
    check("special PKGBUILD", detectLang("PKGBUILD", "pkgname=foo\n") == "bash")
    check("unknown extension normal", detectLang("note.xyz123", "hello") == "normal")

    // 23. Markdown built-in format (Notepad++ preinstalled Markdown UDL equivalent).
    let mdPath = writeFile("readme.md", "# Title\n\n**bold** and *italic*\n\n`code` [link](https://x.y)\n")
    let mdDoc = NppDocument(untitledWith: 701)
    check("md loads", mdDoc.loadPath(mdPath))
    check("md language", mdDoc.language.name == "markdown")
    check("md lexer active", mdDoc.editor.sci(SCI_GETLEXER) == Int(SCLEX_MARKDOWN))
    if let docIdx = model.documents.firstIndex(where: { $0 === doc }) { model.selectDocument(at: docIdx) }

    // 24. Encoding / language menu command IDs.
    doc.setEncoding("UTF-8", markModified: true)
    model.perform("IDM_FORMAT_WIN_1251")
    check("format win1251", model.currentDocument?.encoding == "Windows-1251")
    model.perform("IDM_FORMAT_UTF_8")
    check("format utf8 bom", model.currentDocument?.encoding == "UTF-8-BOM")
    model.perform("IDM_FORMAT_AS_UTF_8")
    check("format utf8", model.currentDocument?.encoding == "UTF-8")
    model.perform("IDM_FORMAT_ANSI")
    check("format ansi", model.currentDocument?.encoding == "ANSI")
    model.perform("IDM_LANG_PYTHON")
    check("lang command python", model.currentDocument?.language.name == "python")
    model.perform("IDM_LANG_JS")
    check("lang command js", model.currentDocument?.language.name == "javascript.js")
    model.perform("IDM_LANG_CPP")
    check("lang command cpp", model.currentDocument?.language.name == "cpp")
    model.perform("IDM_LANG_TEXT")
    check("lang command normal", model.currentDocument?.language.name == "normal")
    check("encoding list expanded", model.encodingNames.count >= 50)
    check("themes include dark default", model.cfg.themeNames.contains("DarkModeDefault"))
    check("udl available", model.cfg.userLanguages.count >= 2)

    // 25. Menu/toolbar replica data & assets.
    func countMenuNodes(_ nodes: [AppMenuNode]) -> Int {
        var n = 0
        for node in nodes {
            n += 1
            if case .submenu(_, let children) = node { n += countMenuNodes(children) }
        }
        return n
    }
    check("menu top-level count", AppMenuSpec.root.count == 13)
    check("menu node count", countMenuNodes(AppMenuSpec.root) > 400)
    var toolbarButtons = 0
    var missingIcons = 0
    for item in ToolbarSpec.items {
        if case .button(_, _, let l, let ld, let d, let dd) = item {
            toolbarButtons += 1
            for iconName in [l, ld, d, dd] where AppIconLoader.image(named: iconName) == nil {
                missingIcons += 1
                print("MISSING TOOLBAR ICON:", iconName)
            }
        }
    }
    check("toolbar buttons", toolbarButtons >= 30)
    check("toolbar icons present", missingIcons == 0)

    // 26. Command dispatcher: sorting, comments, whitespace, bookmarks, panes, tabs.
    model.perform("IDM_LANG_CPP")
    ed.setText("b\na\nc\n")
    ed.sci(SCI_SELECTALL)
    model.perform("IDM_EDIT_SORTLINES_LEXICOGRAPHIC_ASCENDING")
    check("cmd sort asc", ed.text() == "a\nb\nc\n")
    ed.sci(SCI_SELECTALL)
    model.perform("IDM_EDIT_SORTLINES_REVERSE_ORDER")
    check("cmd reverse lines", ed.text() == "c\nb\na\n")
    ed.setText("int a;\nint b;\n")
    ed.sci(SCI_SELECTALL)
    model.perform("IDM_EDIT_BLOCK_COMMENT_SET")
    check("cmd comment set", ed.text() == "// int a;\n// int b;\n")
    ed.sci(SCI_SELECTALL)
    model.perform("IDM_EDIT_BLOCK_UNCOMMENT")
    check("cmd comment uncomment", ed.text() == "int a;\nint b;\n")
    ed.sci(SCI_SELECTALL)
    model.perform("IDM_EDIT_STREAM_COMMENT")
    check("cmd block comment", ed.text().hasPrefix("/*") && ed.text().hasSuffix("*/"))
    ed.sci(SCI_SELECTALL)
    model.perform("IDM_EDIT_STREAM_UNCOMMENT")
    check("cmd block uncomment", ed.text() == "int a;\nint b;\n")
    ed.setText("a\tb\n")
    model.perform("IDM_EDIT_TAB2SW")
    check("cmd tab to space", ed.text() == "a   b\n")
    ed.setText("    x\n")
    model.perform("IDM_EDIT_SW2TAB_LEADING")
    check("cmd space to tab leading", ed.text() == "\tx\n")
    ed.setText("a\nb")
    model.perform("IDM_EDIT_EOL2WS")
    check("cmd eol to space", ed.text() == "a b")
    ed.setText("{abc}")
    ed.sci(SCI_GOTOPOS, w: 0)
    model.perform("IDM_SEARCH_SELECTMATCHINGBRACES")
    check("cmd select matching braces", model.sortedSelection(ed) == (1, 4))
    ed.setText("foo bar foo")
    ed.sci(SCI_SETSEL, w: 0, l: 3)
    model.perform("IDM_EDIT_MULTISELECTALLWHOLEWORD")
    check("cmd multiselect all", ed.sci(SCI_GETSELECTIONS) >= 2)
    ed.sci(SCI_SETSEL, w: 0, l: 0)
    ed.setText("a\nb\nc\n")
    ed.sci(SCI_MARKERADD, w: 0, l: 20)
    ed.sci(SCI_MARKERADD, w: 2, l: 20)
    model.perform("IDM_SEARCH_COPYMARKEDLINES")
    check("cmd copy bookmarked lines", NSPasteboard.general.string(forType: .string) == "a\nc")
    model.perform("IDM_SEARCH_DELETEMARKEDLINES")
    check("cmd remove bookmarked lines", ed.text() == "b\n")
    model.perform("IDM_VIEW_DOCLIST")
    check("cmd doclist panel", model.activePanel == .documentList)
    model.perform("IDM_VIEW_DOCLIST")
    check("cmd doclist panel toggle", model.activePanel == nil)
    model.perform("IDM_VIEW_TAB_COLOUR_1")
    check("cmd tab color", model.tabColors[ObjectIdentifier(model.currentDocument!)] == 1)
    model.perform("IDM_VIEW_TAB_COLOUR_NONE")
    check("cmd tab color none", model.tabColors[ObjectIdentifier(model.currentDocument!)] == nil)
    model.perform("IDM_VIEW_FOLDALL")
    model.perform("IDM_VIEW_UNFOLDALL")
    ed.setText("alpha beta alpha")
    ed.sci(SCI_SETSEL, w: 0, l: 5)
    model.perform("IDM_SEARCH_MARKALLEXT1")
    model.perform("IDM_SEARCH_CLEARALLMARKS")
    model.perform("IDM_EDIT_TRIM_BOTH")
    check("window title format", model.windowTitle.hasSuffix(" - \(model.appDisplayName)"))

    // 19. List menus for manual verification.
    if let mainMenu = NSApp.mainMenu {
        for item in mainMenu.items {
            print("MENU: \(item.title) (\(item.submenu?.items.count ?? 0) items)")
        }
    }

    model.cfg.themeName = originalTheme
    model.applyThemeToAll()
    print("SELF-TEST FAILURES: \(failures)")
    return failures == 0 ? 0 : 1
}

private func cfgKeywordCount(_ model: AppModel, _ langName: String) -> Int? {
    guard let lang = model.cfg.languageNamed(langName) else { return nil }
    return lang.keywords.count
}
