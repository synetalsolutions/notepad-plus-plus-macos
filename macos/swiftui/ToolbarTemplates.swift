import Foundation

/// Maps Notepad++ toolbar command IDs to the Mac Editor Icons template asset names.
/// Template images are tinted automatically for light/dark mode and enabled/disabled states.
enum ToolbarTemplates {
    static let map: [String: String] = [
        "IDM_FILE_NEW": "new-file",
        "IDM_FILE_OPEN": "open-file",
        "IDM_FILE_SAVE": "save",
        "IDM_FILE_SAVEALL": "save-all",
        "IDM_FILE_CLOSE": "close-file",
        "IDM_FILE_CLOSEALL": "close-all",
        "IDM_FILE_PRINT": "print",
        "IDM_EDIT_CUT": "cut",
        "IDM_EDIT_COPY": "copy",
        "IDM_EDIT_PASTE": "paste",
        "IDM_EDIT_UNDO": "undo",
        "IDM_EDIT_REDO": "redo",
        "IDM_SEARCH_FIND": "find",
        "IDM_SEARCH_REPLACE": "replace",
        "IDM_VIEW_ZOOMIN": "zoom-in",
        "IDM_VIEW_ZOOMOUT": "zoom-out",
        "IDM_VIEW_SYNSCROLLV": "split-vertical",
        "IDM_VIEW_SYNSCROLLH": "split-horizontal",
        "IDM_VIEW_WRAP": "word-wrap",
        "IDM_VIEW_ALL_CHARACTERS": "show-all-characters",
        "IDM_VIEW_INDENT_GUIDE": "indent-guides",
        "IDM_LANG_USER_DLG": "language",
        "IDM_VIEW_DOC_MAP": "document-map",
        "IDM_VIEW_DOCLIST": "document-list",
        "IDM_VIEW_FUNC_LIST": "function-list",
        "IDM_VIEW_FILEBROWSER": "folder-sidebar",
        "IDM_VIEW_MONITORING": "monitor-file",
        "IDM_MACRO_STARTRECORDINGMACRO": "macro-record",
        "IDM_MACRO_STOPRECORDINGMACRO": "macro-stop",
        "IDM_MACRO_PLAYBACKRECORDEDMACRO": "macro-play",
        "IDM_MACRO_RUNMULTIMACRODLG": "macro-repeat",
        "IDM_MACRO_SAVECURRENTMACRO": "save",
    ]
}
