import Foundation
import AppKit

// MARK: - Scintilla message helpers

extension NppEditor {
    /// Send a Scintilla message using Swift-friendly scalar types.
    @discardableResult
    func sci(_ message: Int32, w: Int = 0, l: Int = 0) -> Int {
        msg(UInt32(bitPattern: message), wParam: UInt(w), lParam: l)
    }

    /// Send a Scintilla message whose lParam is a UTF-8 string pointer.
    @discardableResult
    func sciString(_ message: Int32, w: Int = 0, _ string: String) -> Int {
        string.withCString { ptr in
            sci(message, w: w, l: Int(bitPattern: UnsafeRawPointer(ptr)))
        }
    }

    /// Send a Scintilla message whose lParam is a UTF-8 string pointer and wParam is the byte length.
    @discardableResult
    func sciStringLength(_ message: Int32, _ string: String) -> Int {
        string.withCString { ptr in
            sci(message, w: string.utf8.count, l: Int(bitPattern: UnsafeRawPointer(ptr)))
        }
    }
}

// MARK: - Small value models

/// Mirrors Notepad++'s status bar parts (Notepad_plus.cpp updateStatusBar).
struct StatusModel: Equatable {
    var line = 1
    var column = 1
    var pos = 1
    var selectionChars = 0
    var selectionLines = 0
    var length = 0
    var lines = 1
    var encoding = "UTF-8"
    var eol = "Unix (LF)"
    var overwrite = false
    var language = "Normal text"
    var docType = "Normal text file"

    var lnColLine: String {
        let ln = AppFormat.commafy(line)
        let col = AppFormat.commafy(column)
        let sel: String
        if selectionChars > 0 {
            sel = "Sel: \(AppFormat.commafy(selectionChars)) | \(AppFormat.commafy(selectionLines))"
        } else {
            sel = "Pos: \(AppFormat.commafy(pos))"
        }
        return "Ln: \(ln)    Col: \(col)    \(sel)"
    }

    var lengthLine: String {
        "length: \(AppFormat.commafy(length))    lines: \(AppFormat.commafy(lines))"
    }
}

struct FindState {
    var find = ""
    var replace = ""
    var matchCase = false
    var wholeWord = false
    var wrap = true
    var inSelection = false
    var regex = false
    var dotAll = false

    var flags: Int {
        var f = 0
        if matchCase { f |= Int(SCFIND_MATCHCASE) }
        if wholeWord { f |= Int(SCFIND_WHOLEWORD) }
        if regex {
            f |= Int(SCFIND_REGEXP)
            f |= Int(SCFIND_POSIX)
        }
        return f
    }

    /// Regex pattern with "." expanded to match newlines when the option is enabled.
    var pattern: String {
        guard regex, dotAll, !find.isEmpty else { return find }
        var out = ""
        var escaped = false
        var inClass = false
        for ch in find {
            if escaped {
                out.append(ch)
                escaped = false
                continue
            }
            if ch == "\\" {
                out.append(ch)
                escaped = true
                continue
            }
            if ch == "[" { inClass = true }
            else if ch == "]" { inClass = false }
            if ch == "." && !inClass {
                out.append("[\\s\\S]")
            } else {
                out.append(ch)
            }
        }
        return out
    }
}

struct TabItem: Identifiable {
    let id: ObjectIdentifier
    let title: String
    let modified: Bool
    let readOnly: Bool
    let colorIndex: Int?
}

struct FindInFilesResult: Identifiable, Hashable {
    let id = UUID()
    let file: String
    let line: Int
    let column: Int
    let text: String
}

enum SidePanelKind: String, Identifiable {
    case documentList
    case functionList
    case workspace
    case documentMap
    var id: String { rawValue }
    var title: String {
        switch self {
        case .documentList: return "Document List"
        case .functionList: return "Function List"
        case .workspace: return "Folder as Workspace"
        case .documentMap: return "Document Map"
        }
    }
}

// MARK: - Misc helpers

enum AppPaths {
    static var supportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let dir = base.appendingPathComponent("Notepad++", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var userPluginsDirectory: URL {
        let dir = supportDirectory.appendingPathComponent("plugins", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var backupDirectory: URL {
        let dir = supportDirectory.appendingPathComponent("backup", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var userThemesDirectory: URL {
        let dir = supportDirectory.appendingPathComponent("themes", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}

enum AppFormat {
    /// Adds thousands separators like Notepad++'s commafyInt.
    static func commafy(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        formatter.usesGroupingSeparator = true
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

func eolName(_ mode: Int32) -> String {
    switch mode {
    case SC_EOL_CRLF: return "Windows (CR LF)"
    case SC_EOL_CR: return "Macintosh (CR)"
    default: return "Unix (LF)"
    }
}

func eolString(_ mode: Int32) -> String {
    switch mode {
    case SC_EOL_CRLF: return "\r\n"
    case SC_EOL_CR: return "\r"
    default: return "\n"
    }
}
