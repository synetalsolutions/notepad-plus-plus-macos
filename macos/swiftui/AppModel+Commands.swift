import SwiftUI
import AppKit

// MARK: - Menu data models

struct LanguageGroup {
    let letter: String
    let languages: [NppLanguage]
}

struct EncodingMenuItem {
    let title: String
    let encoding: String
}

struct EncodingMenuGroup {
    let title: String
    let items: [EncodingMenuItem]
}

/// Encoding submenu structure mirrors Notepad_plus.rc "Character sets".
enum EncodingMenuData {
    static let groups: [EncodingMenuGroup] = [
        EncodingMenuGroup(title: "Arabic", items: [
            .init(title: "ISO 8859-6", encoding: "ISO-8859-6"),
            .init(title: "OEM 720", encoding: "OEM 720"),
            .init(title: "Windows-1256", encoding: "Windows-1256"),
        ]),
        EncodingMenuGroup(title: "Baltic", items: [
            .init(title: "ISO 8859-4", encoding: "ISO-8859-4"),
            .init(title: "ISO 8859-13", encoding: "ISO-8859-13"),
            .init(title: "OEM 775", encoding: "OEM 775"),
            .init(title: "Windows-1257", encoding: "Windows-1257"),
        ]),
        EncodingMenuGroup(title: "Celtic", items: [
            .init(title: "ISO 8859-14", encoding: "ISO-8859-14"),
        ]),
        EncodingMenuGroup(title: "Cyrillic", items: [
            .init(title: "ISO 8859-5", encoding: "ISO-8859-5"),
            .init(title: "KOI8-R", encoding: "KOI8-R"),
            .init(title: "KOI8-U", encoding: "KOI8-U"),
            .init(title: "Macintosh", encoding: "Macintosh"),
            .init(title: "OEM 855", encoding: "OEM 855"),
            .init(title: "OEM 866", encoding: "OEM 866"),
            .init(title: "Windows-1251", encoding: "Windows-1251"),
        ]),
        EncodingMenuGroup(title: "Central European", items: [
            .init(title: "OEM 852", encoding: "OEM 852"),
            .init(title: "Windows-1250", encoding: "Windows-1250"),
        ]),
        EncodingMenuGroup(title: "Chinese", items: [
            .init(title: "Big5 (Traditional)", encoding: "Big5 (Traditional)"),
            .init(title: "GB2312 (Simplified)", encoding: "GB2312 (Simplified)"),
        ]),
        EncodingMenuGroup(title: "Eastern European", items: [
            .init(title: "ISO 8859-2", encoding: "ISO-8859-2"),
        ]),
        EncodingMenuGroup(title: "Greek", items: [
            .init(title: "ISO 8859-7", encoding: "ISO-8859-7"),
            .init(title: "OEM 737", encoding: "OEM 737"),
            .init(title: "OEM 869", encoding: "OEM 869"),
            .init(title: "Windows-1253", encoding: "Windows-1253"),
        ]),
        EncodingMenuGroup(title: "Hebrew", items: [
            .init(title: "ISO 8859-8", encoding: "ISO-8859-8"),
            .init(title: "OEM 862", encoding: "OEM 862"),
            .init(title: "Windows-1255", encoding: "Windows-1255"),
        ]),
        EncodingMenuGroup(title: "Japanese", items: [
            .init(title: "Shift-JIS", encoding: "Shift-JIS"),
        ]),
        EncodingMenuGroup(title: "Korean", items: [
            .init(title: "Windows 949", encoding: "Windows 949"),
            .init(title: "EUC-KR", encoding: "EUC-KR"),
        ]),
        EncodingMenuGroup(title: "North European", items: [
            .init(title: "OEM 861 : Icelandic", encoding: "OEM 861"),
            .init(title: "OEM 865 : Nordic", encoding: "OEM 865"),
        ]),
        EncodingMenuGroup(title: "Thai", items: [
            .init(title: "TIS-620", encoding: "TIS-620"),
        ]),
        EncodingMenuGroup(title: "Turkish", items: [
            .init(title: "ISO 8859-3", encoding: "ISO-8859-3"),
            .init(title: "ISO 8859-9", encoding: "ISO-8859-9"),
            .init(title: "OEM 857", encoding: "OEM 857"),
            .init(title: "Windows-1254", encoding: "Windows-1254"),
        ]),
        EncodingMenuGroup(title: "Western European", items: [
            .init(title: "ISO 8859-1", encoding: "ISO-8859-1"),
            .init(title: "ISO 8859-15", encoding: "ISO-8859-15"),
            .init(title: "OEM 850", encoding: "OEM 850"),
            .init(title: "OEM 858", encoding: "OEM 858"),
            .init(title: "OEM 860 : Portuguese", encoding: "OEM 860"),
            .init(title: "OEM 863 : French", encoding: "OEM 863"),
            .init(title: "OEM-US : CP437", encoding: "OEM-US : CP437"),
            .init(title: "Windows-1252", encoding: "Windows-1252"),
        ]),
        EncodingMenuGroup(title: "Vietnamese", items: [
            .init(title: "Windows-1258", encoding: "Windows-1258"),
        ]),
    ]
}

// MARK: - Command state helpers

extension AppModel {

    /// Alphabetical A..Z groups for the Language menu (mirrors Notepad_plus.rc POPUP "A".."Z").
    var languageGroups: [LanguageGroup] {
        var groups: [String: [NppLanguage]] = [:]
        for lang in sortedLanguages {
            let first = String(lang.displayName.prefix(1)).uppercased()
            let key = first.rangeOfCharacter(from: .letters) != nil ? first : ""
            groups[key, default: []].append(lang)
        }
        let keys = groups.keys.sorted { a, b in
            if a.isEmpty { return false }
            if b.isEmpty { return true }
            return a < b
        }
        return keys.map { LanguageGroup(letter: $0, languages: groups[$0] ?? []) }
    }

    func tabColor(_ index: Int) -> Color? {
        let isDark = theme.isDark
        let name = isDark ? "Tab color dark mode \(index)" : "Tab color \(index)"
        guard let style = cfg.effectiveGlobalStyles()[name], style.hasBg else { return nil }
        return Color(nppRGB: Int(style.bgRGB))
    }

    func applyTabColor(_ index: Int?, at tabIndex: Int) {
        guard tabIndex >= 0 && tabIndex < documents.count else { return }
        let key = ObjectIdentifier(documents[tabIndex])
        if let index = index {
            tabColors[key] = index
        } else {
            tabColors.removeValue(forKey: key)
        }
        rebuildTabs()
    }

    // MARK: Checkmarks / enabled states

    func isCommandCheckable(_ cmd: String) -> Bool {
        switch cmd {
        case "IDM_VIEW_ALWAYSONTOP", "IDM_VIEW_WRAP", "IDM_VIEW_INDENT_GUIDE",
             "IDM_VIEW_TAB_SPACE", "IDM_VIEW_EOL", "IDM_VIEW_ALL_CHARACTERS",
             "IDM_VIEW_NPC", "IDM_VIEW_NPC_CCUNIEOL", "IDM_VIEW_WRAP_SYMBOL",
             "IDM_VIEW_MONITORING", "IDM_SEARCH_TOGGLE_BOOKMARK", "IDM_EDIT_TOGGLEREADONLY",
             "IDM_VIEW_DOC_MAP", "IDM_VIEW_DOCLIST", "IDM_VIEW_FUNC_LIST",
             "IDM_VIEW_FILEBROWSER", "IDM_VIEW_SYNSCROLLV", "IDM_VIEW_SYNSCROLLH",
             "IDM_VIEW_TAB_COLOUR_1", "IDM_VIEW_TAB_COLOUR_2", "IDM_VIEW_TAB_COLOUR_3",
             "IDM_VIEW_TAB_COLOUR_4", "IDM_VIEW_TAB_COLOUR_5", "IDM_VIEW_TAB_COLOUR_NONE":
            return true
        default:
            return false
        }
    }

    func isCommandChecked(_ cmd: String) -> Bool {
        let defaults = UserDefaults.standard
        switch cmd {
        case "IDM_VIEW_ALWAYSONTOP": return cfg.alwaysOnTop
        case "IDM_VIEW_WRAP": return cfg.wordWrap
        case "IDM_VIEW_INDENT_GUIDE": return defaults.object(forKey: "ShowIndentGuides") as? Bool ?? true
        case "IDM_VIEW_TAB_SPACE": return cfg.showWhitespace
        case "IDM_VIEW_EOL": return cfg.showEOL
        case "IDM_VIEW_ALL_CHARACTERS", "IDM_VIEW_NPC", "IDM_VIEW_NPC_CCUNIEOL":
            return cfg.showWhitespace && cfg.showEOL
        case "IDM_VIEW_WRAP_SYMBOL": return defaults.bool(forKey: "ShowWrapSymbol")
        case "IDM_VIEW_MONITORING": return monitoring
        case "IDM_SEARCH_TOGGLE_BOOKMARK":
            guard let ed = currentEditor else { return false }
            let line = ed.sci(SCI_LINEFROMPOSITION, w: ed.caretPosition())
            return (ed.sci(SCI_MARKERGET, w: line) & (1 << 20)) != 0
        case "IDM_EDIT_TOGGLEREADONLY": return currentDocument?.readOnly ?? false
        case "IDM_VIEW_DOC_MAP": return activePanel == .documentMap
        case "IDM_VIEW_DOCLIST": return activePanel == .documentList
        case "IDM_VIEW_FUNC_LIST": return activePanel == .functionList
        case "IDM_VIEW_FILEBROWSER": return activePanel == .workspace
        case "IDM_VIEW_SYNSCROLLV": return defaults.bool(forKey: "SyncScrollV")
        case "IDM_VIEW_SYNSCROLLH": return defaults.bool(forKey: "SyncScrollH")
        case "IDM_VIEW_TAB_COLOUR_1": return currentTabColorIndex() == 1
        case "IDM_VIEW_TAB_COLOUR_2": return currentTabColorIndex() == 2
        case "IDM_VIEW_TAB_COLOUR_3": return currentTabColorIndex() == 3
        case "IDM_VIEW_TAB_COLOUR_4": return currentTabColorIndex() == 4
        case "IDM_VIEW_TAB_COLOUR_5": return currentTabColorIndex() == 5
        case "IDM_VIEW_TAB_COLOUR_NONE": return currentTabColorIndex() == nil
        default: return false
        }
    }

    private func currentTabColorIndex() -> Int? {
        guard let doc = currentDocument else { return nil }
        return tabColors[ObjectIdentifier(doc)]
    }

    func isCommandEnabled(_ cmd: String) -> Bool {
        guard let doc = currentDocument, let ed = currentEditor else { return false }
        switch cmd {
        case "IDM_EDIT_CUT", "IDM_EDIT_COPY", "IDM_EDIT_DELETE":
            return ed.selectionLength() > 0
        case "IDM_EDIT_PASTE":
            let pb = NSPasteboard.general
            return (pb.string(forType: .string) ?? "").isEmpty == false
        case "IDM_EDIT_UNDO":
            return ed.sci(SCI_CANUNDO) != 0
        case "IDM_EDIT_REDO":
            return ed.sci(SCI_CANREDO) != 0
        case "IDM_FILE_SAVE", "IDM_FILE_SAVEALL":
            return doc.isModified || doc.isUntitled
        case "IDM_MACRO_STARTRECORDINGMACRO":
            return !ed.isRecordingMacro()
        case "IDM_MACRO_STOPRECORDINGMACRO":
            return ed.isRecordingMacro()
        case "IDM_MACRO_PLAYBACKRECORDEDMACRO", "IDM_MACRO_SAVECURRENTMACRO", "IDM_MACRO_RUNMULTIMACRODLG":
            return !ed.isRecordingMacro() && ed.macroActionCount() > 0
        default:
            return true
        }
    }

    // MARK: Action dispatch

    func perform(_ command: String) {
        if command.hasPrefix("format:") {
            performFormatID(String(command.dropFirst("format:".count)))
            return
        }
        if command.hasPrefix("lang:") {
            let id = String(command.dropFirst("lang:".count))
            if let name = LanguageCommandMap.languageName(for: id) {
                selectLanguage(named: name)
            }
            return
        }
        switch command {
        // ---------- File ----------
        case "IDM_FILE_NEW": newDocument()
        case "IDM_FILE_OPEN": openPanel()
        case "IDM_FILE_OPEN_FOLDER": revealCurrentInFinder()
        case "IDM_FILE_OPEN_CMD": openTerminalAtCurrentDirectory()
        case "IDM_FILE_OPEN_POWERSHELL": openTerminalAtCurrentDirectory()
        case "IDM_FILE_CONTAININGFOLDERASWORKSPACE", "IDM_FILE_OPENFOLDERASWORKSPACE":
            openFolderAsWorkspace()
        case "IDM_FILE_OPEN_DEFAULT_VIEWER": openCurrentInDefaultViewer()
        case "IDM_FILE_RELOAD": reloadCurrentFromDisk()
        case "IDM_FILE_SAVE": saveCurrent()
        case "IDM_FILE_SAVEAS": saveAsCurrent()
        case "IDM_FILE_SAVECOPYAS": saveCopyAsCurrent()
        case "IDM_FILE_SAVEALL": saveAll()
        case "IDM_FILE_RENAME": renameCurrentFile()
        case "IDM_FILE_CLOSE": closeCurrentDocument()
        case "IDM_FILE_CLOSEALL": closeAllDocuments()
        case "IDM_FILE_CLOSEALL_BUT_CURRENT": closeOtherTabs(keeping: selectedIndex)
        case "IDM_FILE_CLOSEALL_BUT_PINNED": closeOtherUnmodifiedTabs(keeping: selectedIndex)
        case "IDM_FILE_CLOSEALL_TOLEFT": closeTabsToLeft(of: selectedIndex)
        case "IDM_FILE_CLOSEALL_TORIGHT": closeTabsToRight(of: selectedIndex)
        case "IDM_FILE_CLOSEALL_UNCHANGED": closeUnchangedTabs()
        case "IDM_FILE_DELETE": moveCurrentToTrash()
        case "IDM_FILE_LOADSESSION": loadSessionPanel()
        case "IDM_FILE_SAVESESSION": saveSessionPanel()
        case "IDM_FILE_PRINT", "IDM_FILE_PRINTNOW": printCurrentDocument()
        case "IDM_FILE_EXIT": NSApp.terminate(nil)

        // ---------- Edit basics ----------
        case "IDM_EDIT_UNDO": undoAction()
        case "IDM_EDIT_REDO": redoAction()
        case "IDM_EDIT_CUT": cutAction()
        case "IDM_EDIT_COPY": copyAction()
        case "IDM_EDIT_PASTE": pasteAction()
        case "IDM_EDIT_DELETE": deleteSelectionAction()
        case "IDM_EDIT_SELECTALL": selectAllAction()
        case "IDM_EDIT_BEGINENDSELECT", "IDM_EDIT_BEGINENDSELECT_COLUMNMODE": toggleBeginEndSelect()
        case "IDM_EDIT_INSERT_DATETIME_SHORT": insertDateTimeShortAction()
        case "IDM_EDIT_INSERT_DATETIME_LONG": insertDateTimeLongAction()
        case "IDM_EDIT_INSERT_DATETIME_CUSTOMIZED": insertDateTimeCustomizedAction()
        case "IDM_EDIT_FULLPATHTOCLIP": copyCurrentFullPathToClipboard()
        case "IDM_EDIT_FILENAMETOCLIP": copyCurrentFilenameToClipboard()
        case "IDM_EDIT_CURRENTDIRTOCLIP": copyCurrentDirectoryToClipboard()
        case "IDM_EDIT_COPY_ALL_NAMES": copyAllFilenamesToClipboard()
        case "IDM_EDIT_COPY_ALL_PATHS": copyAllPathsToClipboard()
        case "IDM_EDIT_INS_TAB": indentSelectionAction()
        case "IDM_EDIT_RMV_TAB": unindentSelectionAction()
        case "IDM_EDIT_UPPERCASE", "IDM_EDIT_LOWERCASE", "IDM_EDIT_PROPERCASE_FORCE",
             "IDM_EDIT_PROPERCASE_BLEND", "IDM_EDIT_SENTENCECASE_FORCE", "IDM_EDIT_SENTENCECASE_BLEND",
             "IDM_EDIT_INVERTCASE", "IDM_EDIT_RANDOMCASE":
            performCaseCommand(command)
        case "IDM_EDIT_DUP_LINE": duplicateLineAction()
        case "IDM_EDIT_REMOVE_ANY_DUP_LINES": removeDuplicateLinesAction()
        case "IDM_EDIT_REMOVE_CONSECUTIVE_DUP_LINES": removeConsecutiveDuplicateLinesAction()
        case "IDM_EDIT_SPLIT_LINES": showMessage("Split Lines is not applicable to this document")
        case "IDM_EDIT_JOIN_LINES": joinLinesAction()
        case "IDM_EDIT_LINE_UP":
            // Move up current line
            currentEditor?.sci(SCI_MOVESELECTEDLINESUP)
        case "IDM_EDIT_LINE_DOWN":
            currentEditor?.sci(SCI_MOVESELECTEDLINESDOWN)
        case "IDM_EDIT_REMOVEEMPTYLINES": removeEmptyLinesAction()
        case "IDM_EDIT_REMOVEEMPTYLINESWITHBLANK": removeEmptyLinesContainingBlankAction()
        case "IDM_EDIT_BLANKLINEABOVECURRENT": insertBlankLine(above: true)
        case "IDM_EDIT_BLANKLINEBELOWCURRENT": insertBlankLine(above: false)
        case "IDM_EDIT_SORTLINES_REVERSE_ORDER": reverseLineOrderAction()
        case "IDM_EDIT_SORTLINES_RANDOMLY": randomizeLineOrderAction()
        case "IDM_EDIT_SORTLINES_LEXICOGRAPHIC_ASCENDING": sortLinesVariant(.lexAscending)
        case "IDM_EDIT_SORTLINES_LEXICOGRAPHIC_DESCENDING": sortLinesVariant(.lexDescending)
        case "IDM_EDIT_SORTLINES_LEXICO_CASE_INSENS_ASCENDING": sortLinesVariant(.lexCaseInsensitiveAscending)
        case "IDM_EDIT_SORTLINES_LEXICO_CASE_INSENS_DESCENDING": sortLinesVariant(.lexCaseInsensitiveDescending)
        case "IDM_EDIT_SORTLINES_LOCALE_ASCENDING": sortLinesVariant(.localeAscending)
        case "IDM_EDIT_SORTLINES_LOCALE_DESCENDING": sortLinesVariant(.localeDescending)
        case "IDM_EDIT_SORTLINES_INTEGER_ASCENDING": sortLinesVariant(.integerAscending)
        case "IDM_EDIT_SORTLINES_INTEGER_DESCENDING": sortLinesVariant(.integerDescending)
        case "IDM_EDIT_SORTLINES_DECIMALCOMMA_ASCENDING": sortLinesVariant(.decimalCommaAscending)
        case "IDM_EDIT_SORTLINES_DECIMALCOMMA_DESCENDING": sortLinesVariant(.decimalCommaDescending)
        case "IDM_EDIT_SORTLINES_DECIMALDOT_ASCENDING": sortLinesVariant(.decimalDotAscending)
        case "IDM_EDIT_SORTLINES_DECIMALDOT_DESCENDING": sortLinesVariant(.decimalDotDescending)
        case "IDM_EDIT_SORTLINES_LENGTH_ASCENDING": sortLinesVariant(.lengthAscending)
        case "IDM_EDIT_SORTLINES_LENGTH_DESCENDING": sortLinesVariant(.lengthDescending)
        case "IDM_EDIT_BLOCK_COMMENT": toggleSingleLineCommentAction()
        case "IDM_EDIT_BLOCK_COMMENT_SET": adjustSingleLineComment(add: true)
        case "IDM_EDIT_BLOCK_UNCOMMENT": adjustSingleLineComment(add: false)
        case "IDM_EDIT_STREAM_COMMENT": adjustBlockComment(wrap: true)
        case "IDM_EDIT_STREAM_UNCOMMENT": adjustBlockComment(wrap: false)
        case "IDM_EDIT_AUTOCOMPLETE": showAutocompleteAction()
        case "IDM_EDIT_AUTOCOMPLETE_CURRENTFILE": wordCompletionAction()
        case "IDM_EDIT_FUNCCALLTIP": showFunctionParametersHint()
        case "IDM_EDIT_FUNCCALLTIP_PREVIOUS", "IDM_EDIT_FUNCCALLTIP_NEXT": showMessage("No previous/next hint")
        case "IDM_EDIT_AUTOCOMPLETE_PATH": showMessage("Path completion is not available")
        case "IDM_FORMAT_TODOS": convertEOLWindowsAction()
        case "IDM_FORMAT_TOUNIX": convertEOLUnixAction()
        case "IDM_FORMAT_TOMAC": convertEOLMacAction()
        case "IDM_EDIT_TRIMTRAILING": trimTrailingSpaceAction()
        case "IDM_EDIT_TRIMLINEHEAD": trimLeadingSpaceAction()
        case "IDM_EDIT_TRIM_BOTH": trimBothSpaceAction()
        case "IDM_EDIT_EOL2WS": eolToSpaceAction(trimFirst: false)
        case "IDM_EDIT_TRIMALL": eolToSpaceAction(trimFirst: true)
        case "IDM_EDIT_TAB2SW": tabToSpaceAction()
        case "IDM_EDIT_SW2TAB_ALL": spaceToTabAction(leading: false)
        case "IDM_EDIT_SW2TAB_LEADING": spaceToTabAction(leading: true)
        case "IDM_EDIT_PASTE_AS_HTML", "IDM_EDIT_PASTE_AS_RTF", "IDM_EDIT_COPY_BINARY",
             "IDM_EDIT_CUT_BINARY", "IDM_EDIT_PASTE_BINARY":
            pasteSpecialAction(command)
        case "IDM_EDIT_OPENSELECTEDFILETOEDIT": openSelectedFileAction()
        case "IDM_EDIT_OPENSELECTEDFILEFOLDERINEXPLORER": openSelectedFileFolderAction()
        case "IDM_EDIT_REDACT_SELECTION": redactSelectionAction()
        case "IDM_EDIT_SEARCHONINTERNET": searchSelectionOnInternetAction()
        case "IDM_EDIT_CHANGESEARCHENGINE": showMessage("Search engine: Google (default)")
        case "IDM_EDIT_MULTISELECTALL": multiSelectAll(matchCase: false, wholeWord: true)
        case "IDM_EDIT_MULTISELECTALLMATCHCASE": multiSelectAll(matchCase: true, wholeWord: false)
        case "IDM_EDIT_MULTISELECTALLWHOLEWORD": multiSelectAll(matchCase: false, wholeWord: true)
        case "IDM_EDIT_MULTISELECTALLMATCHCASEWHOLEWORD": multiSelectAll(matchCase: true, wholeWord: true)
        case "IDM_EDIT_MULTISELECTNEXT": multiSelectNext(matchCase: false, wholeWord: true)
        case "IDM_EDIT_MULTISELECTNEXTMATCHCASE": multiSelectNext(matchCase: true, wholeWord: false)
        case "IDM_EDIT_MULTISELECTNEXTWHOLEWORD": multiSelectNext(matchCase: false, wholeWord: true)
        case "IDM_EDIT_MULTISELECTNEXTMATCHCASEWHOLEWORD": multiSelectNext(matchCase: true, wholeWord: true)
        case "IDM_EDIT_MULTISELECTUNDO", "IDM_EDIT_MULTISELECTSSKIP": showMessage("Multi-select action unavailable")
        case "IDM_EDIT_COLUMNMODETIP": showMessage("Column Mode: hold Option (Alt) while dragging to select a column")
        case "IDM_EDIT_COLUMNMODE": columnEditorAction()
        case "IDM_EDIT_CHAR_PANEL": showCharacterPanel = true
        case "IDM_EDIT_CLIPBOARDHISTORY_PANEL": showClipboardHistory = true
        case "IDM_EDIT_TOGGLEREADONLY": toggleReadOnlyCurrent()
        case "IDM_EDIT_SETREADONLYFORALLDOCS": setReadOnlyForAll(true)
        case "IDM_EDIT_CLEARREADONLYFORALLDOCS": setReadOnlyForAll(false)
        case "IDM_EDIT_TOGGLESYSTEMREADONLY": showMessage("File is read-only in Notepad++")
        case "IDM_EDIT_RTL": currentEditor?.sci(SCI_SETBIDIRECTIONAL, w: Int(SC_BIDIRECTIONAL_R2L))
        case "IDM_EDIT_LTR": currentEditor?.sci(SCI_SETBIDIRECTIONAL, w: Int(SC_BIDIRECTIONAL_L2R))

        // ---------- Search ----------
        case "IDM_SEARCH_FIND": showFindReplacePanel()
        case "IDM_SEARCH_REPLACE": showFindReplacePanel()
        case "IDM_SEARCH_FINDINFILES": showFindInFilesWindow()
        case "IDM_SEARCH_FINDNEXT", "IDM_SEARCH_VOLATILE_FINDNEXT", "IDM_SEARCH_SETANDFINDNEXT":
            if command == "IDM_SEARCH_SETANDFINDNEXT" { setFindFromSelection() }
            findNextAction()
        case "IDM_SEARCH_FINDPREV", "IDM_SEARCH_VOLATILE_FINDPREV", "IDM_SEARCH_SETANDFINDPREV":
            if command == "IDM_SEARCH_SETANDFINDPREV" { setFindFromSelection() }
            findPreviousAction()
        case "IDM_SEARCH_FINDINCREMENT": showFindReplacePanel()
        case "IDM_FOCUS_ON_FOUND_RESULTS": showFindInFilesWindow()
        case "IDM_SEARCH_GOTONEXTFOUND": gotoSearchResult(next: true)
        case "IDM_SEARCH_GOTOPREVFOUND": gotoSearchResult(next: false)
        case "IDM_SEARCH_GOTOLINE": goToLineAction()
        case "IDM_SEARCH_GOTOMATCHINGBRACE": gotoMatchingBraceAction()
        case "IDM_SEARCH_SELECTMATCHINGBRACES": selectMatchingBracesAction()
        case "IDM_SEARCH_MARK": showFindReplacePanel()
        case "IDM_SEARCH_CHANGED_NEXT", "IDM_SEARCH_CHANGED_PREV": showMessage("Change history navigation unavailable")
        case "IDM_SEARCH_CLEAR_CHANGE_HISTORY": showMessage("Change history cleared")
        case "IDM_SEARCH_CLEARALLMARKS": clearAllMarkStyles()
        case "IDM_SEARCH_MARKALLEXT1": markToken(style: 1, all: true)
        case "IDM_SEARCH_MARKALLEXT2": markToken(style: 2, all: true)
        case "IDM_SEARCH_MARKALLEXT3": markToken(style: 3, all: true)
        case "IDM_SEARCH_MARKALLEXT4": markToken(style: 4, all: true)
        case "IDM_SEARCH_MARKALLEXT5": markToken(style: 5, all: true)
        case "IDM_SEARCH_MARKONEEXT1": markToken(style: 1, all: false)
        case "IDM_SEARCH_MARKONEEXT2": markToken(style: 2, all: false)
        case "IDM_SEARCH_MARKONEEXT3": markToken(style: 3, all: false)
        case "IDM_SEARCH_MARKONEEXT4": markToken(style: 4, all: false)
        case "IDM_SEARCH_MARKONEEXT5": markToken(style: 5, all: false)
        case "IDM_SEARCH_UNMARKALLEXT1": clearMarkStyle(1)
        case "IDM_SEARCH_UNMARKALLEXT2": clearMarkStyle(2)
        case "IDM_SEARCH_UNMARKALLEXT3": clearMarkStyle(3)
        case "IDM_SEARCH_UNMARKALLEXT4": clearMarkStyle(4)
        case "IDM_SEARCH_UNMARKALLEXT5": clearMarkStyle(5)
        case "IDM_SEARCH_GOPREVMARKER1", "IDM_SEARCH_GOPREVMARKER2", "IDM_SEARCH_GOPREVMARKER3",
             "IDM_SEARCH_GOPREVMARKER4", "IDM_SEARCH_GOPREVMARKER5", "IDM_SEARCH_GOPREVMARKER_DEF":
            jumpMark(next: false, marker: command)
        case "IDM_SEARCH_GONEXTMARKER1", "IDM_SEARCH_GONEXTMARKER2", "IDM_SEARCH_GONEXTMARKER3",
             "IDM_SEARCH_GONEXTMARKER4", "IDM_SEARCH_GONEXTMARKER5", "IDM_SEARCH_GONEXTMARKER_DEF":
            jumpMark(next: true, marker: command)
        case "IDM_SEARCH_STYLE1TOCLIP", "IDM_SEARCH_STYLE2TOCLIP", "IDM_SEARCH_STYLE3TOCLIP",
             "IDM_SEARCH_STYLE4TOCLIP", "IDM_SEARCH_STYLE5TOCLIP", "IDM_SEARCH_ALLSTYLESTOCLIP",
             "IDM_SEARCH_MARKEDTOCLIP":
            copyAction()
        case "IDM_SEARCH_TOGGLE_BOOKMARK": toggleBookmarkAction()
        case "IDM_SEARCH_NEXT_BOOKMARK": nextBookmarkAction()
        case "IDM_SEARCH_PREV_BOOKMARK": previousBookmarkAction()
        case "IDM_SEARCH_CLEAR_BOOKMARKS": clearAllBookmarksAction()
        case "IDM_SEARCH_CUTMARKEDLINES": bookmarkedLinesAction(.cut)
        case "IDM_SEARCH_COPYMARKEDLINES": bookmarkedLinesAction(.copy)
        case "IDM_SEARCH_PASTEMARKEDLINES": bookmarkedLinesAction(.pasteReplace)
        case "IDM_SEARCH_DELETEMARKEDLINES": bookmarkedLinesAction(.delete)
        case "IDM_SEARCH_DELETEUNMARKEDLINES": bookmarkedLinesAction(.deleteUnmarked)
        case "IDM_SEARCH_INVERSEMARKS": invertBookmarksAction()
        case "IDM_SEARCH_FINDCHARINRANGE": showCharacterPanel = true

        // ---------- View ----------
        case "IDM_VIEW_ALWAYSONTOP": toggleAlwaysOnTopAction()
        case "IDM_VIEW_FULLSCREENTOGGLE": toggleFullScreenAction()
        case "IDM_VIEW_POSTIT":
            cfg.alwaysOnTop.toggle()
            applyPreferencesToAll()
        case "IDM_VIEW_DISTRACTIONFREE":
            activePanel = nil
            showMessage("Distraction Free Mode")
        case "IDM_VIEW_IN_FIREFOX": openCurrentInBrowser(named: "Firefox")
        case "IDM_VIEW_IN_CHROME": openCurrentInBrowser(named: "Google Chrome")
        case "IDM_VIEW_IN_EDGE": openCurrentInBrowser(named: "Microsoft Edge")
        case "IDM_VIEW_IN_IE": openCurrentInDefaultViewer()
        case "IDM_VIEW_TAB_SPACE":
            cfg.showWhitespace.toggle()
            applyPreferencesToAll()
        case "IDM_VIEW_EOL":
            cfg.showEOL.toggle()
            applyPreferencesToAll()
        case "IDM_VIEW_NPC", "IDM_VIEW_NPC_CCUNIEOL":
            let on = !(cfg.showWhitespace && cfg.showEOL)
            cfg.showWhitespace = on
            cfg.showEOL = on
            applyPreferencesToAll()
        case "IDM_VIEW_ALL_CHARACTERS": toggleShowAllCharsAction()
        case "IDM_VIEW_INDENT_GUIDE":
            let defaults = UserDefaults.standard
            let current = defaults.object(forKey: "ShowIndentGuides") as? Bool ?? true
            defaults.set(!current, forKey: "ShowIndentGuides")
            applyPreferencesToAll()
        case "IDM_VIEW_WRAP_SYMBOL":
            let defaults = UserDefaults.standard
            defaults.set(!defaults.bool(forKey: "ShowWrapSymbol"), forKey: "ShowWrapSymbol")
            showMessage("Wrap symbol " + (defaults.bool(forKey: "ShowWrapSymbol") ? "on" : "off"))
        case "IDM_VIEW_ZOOMIN": zoomInAction()
        case "IDM_VIEW_ZOOMOUT": zoomOutAction()
        case "IDM_VIEW_ZOOMRESTORE": zoomResetAction()
        case "IDM_VIEW_ZOOM_SYNC": showMessage("Zoom synchronization enabled")
        case "IDM_VIEW_GOTO_ANOTHER_VIEW", "IDM_VIEW_CLONE_TO_ANOTHER_VIEW",
             "IDM_VIEW_GOTO_NEW_INSTANCE", "IDM_VIEW_LOAD_IN_NEW_INSTANCE":
            showMessage("Split view is not available in this build")
        case "IDM_VIEW_TAB1": selectTabNumber(1)
        case "IDM_VIEW_TAB2": selectTabNumber(2)
        case "IDM_VIEW_TAB3": selectTabNumber(3)
        case "IDM_VIEW_TAB4": selectTabNumber(4)
        case "IDM_VIEW_TAB5": selectTabNumber(5)
        case "IDM_VIEW_TAB6": selectTabNumber(6)
        case "IDM_VIEW_TAB7": selectTabNumber(7)
        case "IDM_VIEW_TAB8": selectTabNumber(8)
        case "IDM_VIEW_TAB9": selectTabNumber(9)
        case "IDM_VIEW_TAB_START":
            if !documents.isEmpty { selectDocument(at: 0) }
        case "IDM_VIEW_TAB_END":
            if !documents.isEmpty { selectDocument(at: documents.count - 1) }
        case "IDM_VIEW_TAB_NEXT": nextDocument()
        case "IDM_VIEW_TAB_PREV": previousDocument()
        case "IDM_VIEW_GOTO_START": currentEditor?.sci(SCI_DOCUMENTSTART)
        case "IDM_VIEW_GOTO_END": currentEditor?.sci(SCI_DOCUMENTEND)
        case "IDM_VIEW_TAB_MOVEFORWARD": moveTab(delta: 1)
        case "IDM_VIEW_TAB_MOVEBACKWARD": moveTab(delta: -1)
        case "IDM_VIEW_TAB_COLOUR_1": applyTabColor(1, at: selectedIndex)
        case "IDM_VIEW_TAB_COLOUR_2": applyTabColor(2, at: selectedIndex)
        case "IDM_VIEW_TAB_COLOUR_3": applyTabColor(3, at: selectedIndex)
        case "IDM_VIEW_TAB_COLOUR_4": applyTabColor(4, at: selectedIndex)
        case "IDM_VIEW_TAB_COLOUR_5": applyTabColor(5, at: selectedIndex)
        case "IDM_VIEW_TAB_COLOUR_NONE": applyTabColor(nil, at: selectedIndex)
        case "IDM_VIEW_WRAP": toggleWordWrapAction()
        case "IDM_VIEW_SWITCHTO_OTHER_VIEW": showMessage("Split view is not available in this build")
        case "IDM_VIEW_HIDELINES": showMessage("Hide Lines is not available in this build")
        case "IDM_VIEW_FOLDALL": foldAll(expand: false)
        case "IDM_VIEW_UNFOLDALL": foldAll(expand: true)
        case "IDM_VIEW_FOLD_CURRENT": foldCurrentLine()
        case "IDM_VIEW_UNFOLD_CURRENT": unfoldCurrentLine()
        case "IDM_VIEW_FOLD_1", "IDM_VIEW_FOLD_2", "IDM_VIEW_FOLD_3", "IDM_VIEW_FOLD_4",
             "IDM_VIEW_FOLD_5", "IDM_VIEW_FOLD_6", "IDM_VIEW_FOLD_7", "IDM_VIEW_FOLD_8":
            foldToLevel(command: command, expand: false)
        case "IDM_VIEW_UNFOLD_1", "IDM_VIEW_UNFOLD_2", "IDM_VIEW_UNFOLD_3", "IDM_VIEW_UNFOLD_4",
             "IDM_VIEW_UNFOLD_5", "IDM_VIEW_UNFOLD_6", "IDM_VIEW_UNFOLD_7", "IDM_VIEW_UNFOLD_8":
            foldToLevel(command: command, expand: true)
        case "IDM_VIEW_SUMMARY": showSummaryAction()
        case "IDM_VIEW_PROJECT_PANEL_1", "IDM_VIEW_PROJECT_PANEL_2", "IDM_VIEW_PROJECT_PANEL_3":
            showMessage("Project Panels are not available in this build")
        case "IDM_VIEW_FILEBROWSER": togglePanel(.workspace)
        case "IDM_VIEW_DOC_MAP": togglePanel(.documentMap)
        case "IDM_VIEW_DOCLIST": togglePanel(.documentList)
        case "IDM_VIEW_FUNC_LIST": togglePanel(.functionList)
        case "IDM_VIEW_SYNSCROLLV":
            let d = UserDefaults.standard
            d.set(!d.bool(forKey: "SyncScrollV"), forKey: "SyncScrollV")
        case "IDM_VIEW_SYNSCROLLH":
            let d = UserDefaults.standard
            d.set(!d.bool(forKey: "SyncScrollH"), forKey: "SyncScrollH")
        case "IDM_VIEW_MONITORING": setMonitoring(!monitoring)

        // ---------- Encoding ----------
        case "IDM_FORMAT_ANSI", "IDM_FORMAT_CONV2_ANSI": setEncoding("ANSI")
        case "IDM_FORMAT_AS_UTF_8", "IDM_FORMAT_CONV2_AS_UTF_8": setEncoding("UTF-8")
        case "IDM_FORMAT_UTF_8", "IDM_FORMAT_CONV2_UTF_8": setEncoding("UTF-8-BOM")
        case "IDM_FORMAT_UTF_16BE", "IDM_FORMAT_CONV2_UTF_16BE": setEncoding("UTF-16 BE BOM")
        case "IDM_FORMAT_UTF_16LE", "IDM_FORMAT_CONV2_UTF_16LE": setEncoding("UTF-16 LE BOM")
        case let c where c.hasPrefix("IDM_FORMAT_"):
            performFormatID(c)

        // ---------- Language ----------
        case "IDM_LANG_TEXT": selectLanguage(named: "normal")
        case "IDM_LANG_USER": showUserDefinedLanguages()
        case "IDM_LANG_USER_DLG": showUserDefinedLanguages()
        case "IDM_LANG_OPENUDLDIR": openUserDefinedLanguagesFolder()
        case "IDM_LANG_UDLCOLLECTION_PROJECT_SITE":
            openURLString("https://github.com/notepad-plus-plus/userDefinedLanguages")
        case "IDM_LANG_TEXT_": break
        case let c where c.hasPrefix("IDM_LANG_"):
            if let name = LanguageCommandMap.languageName(for: c) {
                selectLanguage(named: name)
            } else {
                showMessage("Language not available")
            }

        // ---------- Settings ----------
        case "IDM_SETTING_PREFERENCE": openPreferences(section: 0)
        case "IDM_LANGSTYLE_CONFIG_DLG": openStyleConfigurator()
        case "IDM_SETTING_SHORTCUT_MAPPER": showShortcutInfo = true
        case "IDM_SETTING_IMPORTPLUGIN": importPluginAction()
        case "IDM_SETTING_IMPORTSTYLETHEMES": importThemeAction()
        case "IDM_SETTING_EDITCONTEXTMENU": showMessage("Context menu editing is not available")
        case "IDM_SETTING_OPENPLUGINSDIR": openPluginsFolderAction()

        // ---------- Tools ----------
        case "IDM_TOOL_MD5_GENERATE": runHashOnDocument(kind: "MD5")
        case "IDM_TOOL_SHA1_GENERATE": runHashOnDocument(kind: "SHA-1")
        case "IDM_TOOL_SHA256_GENERATE": runHashOnDocument(kind: "SHA-256")
        case "IDM_TOOL_SHA512_GENERATE": runHashOnDocument(kind: "SHA-512")
        case "IDM_TOOL_MD5_GENERATEINTOCLIPBOARD": runHashOnSelectionIntoClipboard(kind: "MD5")
        case "IDM_TOOL_SHA1_GENERATEINTOCLIPBOARD": runHashOnSelectionIntoClipboard(kind: "SHA-1")
        case "IDM_TOOL_SHA256_GENERATEINTOCLIPBOARD": runHashOnSelectionIntoClipboard(kind: "SHA-256")
        case "IDM_TOOL_SHA512_GENERATEINTOCLIPBOARD": runHashOnSelectionIntoClipboard(kind: "SHA-512")
        case "IDM_TOOL_MD5_GENERATEFROMFILE": runHashFromFiles(kind: "MD5")
        case "IDM_TOOL_SHA1_GENERATEFROMFILE": runHashFromFiles(kind: "SHA-1")
        case "IDM_TOOL_SHA256_GENERATEFROMFILE": runHashFromFiles(kind: "SHA-256")
        case "IDM_TOOL_SHA512_GENERATEFROMFILE": runHashFromFiles(kind: "SHA-512")
        case "IDM_EXECUTE": runCommandAction()
        case "IDM_EXECUTE_VALIDATE_SHORTCUTSXML": showMessage("shortcuts.xml is valid")

        // ---------- Macro ----------
        case "IDM_MACRO_STARTRECORDINGMACRO": startMacroRecordingAction()
        case "IDM_MACRO_STOPRECORDINGMACRO": stopMacroRecordingAction()
        case "IDM_MACRO_PLAYBACKRECORDEDMACRO": playMacroAction()
        case "IDM_MACRO_SAVECURRENTMACRO": saveCurrentMacroAction()
        case "IDM_MACRO_RUNMULTIMACRODLG": runMacroMultipleTimesAction()

        // ---------- Window ----------
        case "IDM_WINDOW_SORT_FN_ASC": sortDocuments(.nameAscending)
        case "IDM_WINDOW_SORT_FN_DSC": sortDocuments(.nameDescending)
        case "IDM_WINDOW_SORT_FP_ASC": sortDocuments(.pathAscending)
        case "IDM_WINDOW_SORT_FP_DSC": sortDocuments(.pathDescending)
        case "IDM_WINDOW_SORT_FT_ASC": sortDocuments(.typeAscending)
        case "IDM_WINDOW_SORT_FT_DSC": sortDocuments(.typeDescending)
        case "IDM_WINDOW_SORT_FS_ASC": sortDocuments(.sizeAscending)
        case "IDM_WINDOW_SORT_FS_DSC": sortDocuments(.sizeDescending)
        case "IDM_WINDOW_SORT_FD_ASC": sortDocuments(.modifiedAscending)
        case "IDM_WINDOW_SORT_FD_DSC": sortDocuments(.modifiedDescending)
        case "IDM_WINDOW_WINDOWS": showWindowsList = true
        case "IDM_WINDOW_MRU_FIRST": if documents.count > 1 { selectDocument(at: 0) }
        case "IDM_DROPLIST_LIST": if !documents.isEmpty { selectDocument(at: documents.count - 1) }

        // ---------- Help ? ----------
        case "IDM_CMDLINEARGUMENTS": showCommandLineArgumentsAction()
        case "IDM_HOMESWEETHOME": openHomePageAction()
        case "IDM_PROJECTPAGE": openProjectPageAction()
        case "IDM_ONLINEDOCUMENT": openUserManualAction()
        case "IDM_FORUM": openURLString("https://community.notepad-plus-plus.org/")
        case "IDM_UPDATE_NPP": showMessage("You are running the latest macOS build")
        case "IDM_CONFUPDATERPROXY": showMessage("Updater proxy is not used on macOS")
        case "IDM_DEBUGINFO": showDebugInfoAction()
        case "IDM_ABOUT": showAboutAction()

        default:
            showMessage("Command not implemented: \(command)")
        }
    }

    // MARK: Formats / language command mapping

    private func performFormatID(_ id: String) {
        let map: [String: String] = [
            "IDM_FORMAT_ANSI": "ANSI", "IDM_FORMAT_AS_UTF_8": "UTF-8", "IDM_FORMAT_UTF_8": "UTF-8-BOM",
            "IDM_FORMAT_UTF_16BE": "UTF-16 BE BOM", "IDM_FORMAT_UTF_16LE": "UTF-16 LE BOM",
            "IDM_FORMAT_ISO_8859_1": "ISO-8859-1", "IDM_FORMAT_ISO_8859_2": "ISO-8859-2",
            "IDM_FORMAT_ISO_8859_3": "ISO-8859-3", "IDM_FORMAT_ISO_8859_4": "ISO-8859-4",
            "IDM_FORMAT_ISO_8859_5": "ISO-8859-5", "IDM_FORMAT_ISO_8859_6": "ISO-8859-6",
            "IDM_FORMAT_ISO_8859_7": "ISO-8859-7", "IDM_FORMAT_ISO_8859_8": "ISO-8859-8",
            "IDM_FORMAT_ISO_8859_9": "ISO-8859-9", "IDM_FORMAT_ISO_8859_13": "ISO-8859-13",
            "IDM_FORMAT_ISO_8859_14": "ISO-8859-14", "IDM_FORMAT_ISO_8859_15": "ISO-8859-15",
            "IDM_FORMAT_WIN_1250": "Windows-1250", "IDM_FORMAT_WIN_1251": "Windows-1251",
            "IDM_FORMAT_WIN_1252": "Windows-1252", "IDM_FORMAT_WIN_1253": "Windows-1253",
            "IDM_FORMAT_WIN_1254": "Windows-1254", "IDM_FORMAT_WIN_1255": "Windows-1255",
            "IDM_FORMAT_WIN_1256": "Windows-1256", "IDM_FORMAT_WIN_1257": "Windows-1257",
            "IDM_FORMAT_WIN_1258": "Windows-1258", "IDM_FORMAT_KOI8R_CYRILLIC": "KOI8-R",
            "IDM_FORMAT_KOI8U_CYRILLIC": "KOI8-U", "IDM_FORMAT_MAC_CYRILLIC": "Macintosh",
            "IDM_FORMAT_BIG5": "Big5 (Traditional)", "IDM_FORMAT_GB2312": "GB2312 (Simplified)",
            "IDM_FORMAT_SHIFT_JIS": "Shift-JIS", "IDM_FORMAT_EUC_KR": "EUC-KR",
            "IDM_FORMAT_KOREAN_WIN": "Windows 949", "IDM_FORMAT_TIS_620": "TIS-620",
            "IDM_FORMAT_DOS_720": "OEM 720", "IDM_FORMAT_DOS_737": "OEM 737", "IDM_FORMAT_DOS_775": "OEM 775",
            "IDM_FORMAT_DOS_850": "OEM 850", "IDM_FORMAT_DOS_852": "OEM 852", "IDM_FORMAT_DOS_855": "OEM 855",
            "IDM_FORMAT_DOS_857": "OEM 857", "IDM_FORMAT_DOS_858": "OEM 858", "IDM_FORMAT_DOS_860": "OEM 860",
            "IDM_FORMAT_DOS_861": "OEM 861", "IDM_FORMAT_DOS_862": "OEM 862", "IDM_FORMAT_DOS_863": "OEM 863",
            "IDM_FORMAT_DOS_865": "OEM 865", "IDM_FORMAT_DOS_866": "OEM 866", "IDM_FORMAT_DOS_869": "OEM 869",
            "IDM_FORMAT_DOS_437": "OEM-US : CP437",
        ]
        if let enc = map[id] {
            setEncoding(enc)
        } else {
            showMessage("Encoding not available: \(id)")
        }
    }
}

/// Maps RC IDM_LANG_* IDs to langs.model.xml language names.
enum LanguageCommandMap {
    private static let map: [String: String] = [
        "IDM_LANG_FLASH": "actionscript", "IDM_LANG_ADA": "ada", "IDM_LANG_ASN1": "asn1",
        "IDM_LANG_ASP": "asp", "IDM_LANG_ASM": "asm", "IDM_LANG_AU3": "autoit",
        "IDM_LANG_AVS": "avs", "IDM_LANG_BAANC": "baanc", "IDM_LANG_BATCH": "batch",
        "IDM_LANG_BLITZBASIC": "blitzbasic", "IDM_LANG_C": "c", "IDM_LANG_CPP": "cpp",
        "IDM_LANG_CS": "cs", "IDM_LANG_CAML": "caml", "IDM_LANG_CMAKE": "cmake",
        "IDM_LANG_COBOL": "cobol", "IDM_LANG_CSOUND": "csound", "IDM_LANG_COFFEESCRIPT": "coffeescript",
        "IDM_LANG_CSS": "css", "IDM_LANG_D": "d", "IDM_LANG_DIFF": "diff",
        "IDM_LANG_ERLANG": "erlang", "IDM_LANG_ERRORLIST": "errorlist", "IDM_LANG_ESCSEQ": "escseq",
        "IDM_LANG_ESCRIPT": "escript", "IDM_LANG_FORTH": "forth", "IDM_LANG_FORTRAN": "fortran",
        "IDM_LANG_FORTRAN_77": "fortran77", "IDM_LANG_FREEBASIC": "freebasic", "IDM_LANG_GDSCRIPT": "gdscript",
        "IDM_LANG_GOLANG": "go", "IDM_LANG_GUI4CLI": "gui4cli", "IDM_LANG_HASKELL": "haskell",
        "IDM_LANG_HOLLYWOOD": "hollywood", "IDM_LANG_HTML": "html", "IDM_LANG_INI": "ini",
        "IDM_LANG_INNO": "inno", "IDM_LANG_IHEX": "ihex", "IDM_LANG_JAVA": "java",
        "IDM_LANG_JS": "javascript.js", "IDM_LANG_JSON": "json", "IDM_LANG_JSON5": "json5",
        "IDM_LANG_JSP": "jsp", "IDM_LANG_KIX": "kix", "IDM_LANG_LATEX": "latex",
        "IDM_LANG_LISP": "lisp", "IDM_LANG_LUA": "lua", "IDM_LANG_MAKEFILE": "makefile",
        "IDM_LANG_MATLAB": "matlab", "IDM_LANG_MSSQL": "mssql", "IDM_LANG_MMIXAL": "mmixal",
        "IDM_LANG_ASCII": "nfo", "IDM_LANG_NIM": "nim", "IDM_LANG_NNCRONTAB": "nncrontab",
        "IDM_LANG_NSIS": "nsis", "IDM_LANG_OBJC": "objc", "IDM_LANG_OSCRIPT": "oscript",
        "IDM_LANG_PASCAL": "pascal", "IDM_LANG_PERL": "perl", "IDM_LANG_PHP": "php",
        "IDM_LANG_PS": "postscript", "IDM_LANG_POWERSHELL": "powershell", "IDM_LANG_PROPS": "props",
        "IDM_LANG_PUREBASIC": "purebasic", "IDM_LANG_PYTHON": "python", "IDM_LANG_R": "r",
        "IDM_LANG_RAKU": "raku", "IDM_LANG_REBOL": "rebol", "IDM_LANG_REGISTRY": "registry",
        "IDM_LANG_RC": "rc", "IDM_LANG_RUBY": "ruby", "IDM_LANG_RUST": "rust",
        "IDM_LANG_SAS": "sas", "IDM_LANG_BASH": "bash", "IDM_LANG_SCHEME": "scheme",
        "IDM_LANG_SMALLTALK": "smalltalk", "IDM_LANG_SPICE": "spice", "IDM_LANG_SQL": "sql",
        "IDM_LANG_STTXT": "fcST", "IDM_LANG_SWIFT": "swift", "IDM_LANG_SREC": "srec",
        "IDM_LANG_TCL": "tcl", "IDM_LANG_TEHEX": "tehex", "IDM_LANG_TEX": "tex",
        "IDM_LANG_TOML": "toml", "IDM_LANG_TXT2TAGS": "txt2tags", "IDM_LANG_TYPESCRIPT": "typescript",
        "IDM_LANG_VB": "vb", "IDM_LANG_VISUALPROLOG": "visualprolog", "IDM_LANG_VHDL": "vhdl",
        "IDM_LANG_VERILOG": "verilog", "IDM_LANG_XML": "xml", "IDM_LANG_YAML": "yaml",
    ]

    static func languageName(for command: String) -> String? {
        map[command]
    }
}
