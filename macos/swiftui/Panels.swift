import SwiftUI
import AppKit

/// Notepad++ Edit > Character Panel (ASCII / extended characters table).
struct CharacterPanelView: View {
    @EnvironmentObject var model: AppModel

    private let columns = Array(repeating: GridItem(.fixed(34), spacing: 4), count: 12)

    private var chars: [(code: Int, char: String)] {
        var result: [(Int, String)] = []
        for code in 32...126 {
            if let scalar = UnicodeScalar(code) {
                result.append((code, String(Character(scalar))))
            }
        }
        for code in 160...255 {
            if let scalar = UnicodeScalar(code) {
                result.append((code, String(Character(scalar))))
            }
        }
        return result
    }

    var body: some View {
        let theme = model.theme
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Character Panel")
                    .font(.headline)
                Spacer()
                Text("Click a character to insert at the caret")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Close") { model.showCharacterPanel = false }
                    .keyboardShortcut(.cancelAction)
            }
            ScrollView {
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(chars, id: \.code) { item in
                        Button {
                            insert(item.char)
                        } label: {
                            VStack(spacing: 1) {
                                Text(item.char)
                                    .font(.system(size: 14, design: .monospaced))
                                    .foregroundStyle(theme.text)
                                Text("\(item.code)")
                                    .font(.system(size: 8))
                                    .foregroundStyle(theme.disabledText)
                            }
                            .frame(width: 34, height: 32)
                            .background(theme.softerBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                        }
                        .buttonStyle(.plain)
                        .help("Code \(item.code)")
                    }
                }
                .padding(2)
            }
        }
        .padding(16)
        .frame(width: 520, height: 520)
        .background(theme.background)
    }

    private func insert(_ char: String) {
        guard let ed = model.currentEditor else { return }
        ed.sci(SCI_BEGINUNDOACTION)
        _ = ed.sciStringLength(SCI_REPLACESEL, char)
        ed.sci(SCI_ENDUNDOACTION)
        model.refreshStatus()
    }
}

/// Notepad++ Edit > Clipboard History.
struct ClipboardHistoryView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let theme = model.theme
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Clipboard History")
                    .font(.headline)
                Spacer()
                Button("Paste Current Clipboard") {
                    if let s = NSPasteboard.general.string(forType: .string) {
                        insert(s)
                    }
                }
                Button("Refresh") {
                    if let s = NSPasteboard.general.string(forType: .string), !s.isEmpty {
                        if !model.clipboardHistory.contains(s) {
                            model.clipboardHistory.insert(s, at: 0)
                            if model.clipboardHistory.count > 30 { model.clipboardHistory.removeLast() }
                        }
                    }
                }
                Button("Clear") { model.clipboardHistory = [] }
                Button("Close") { model.showClipboardHistory = false }
                    .keyboardShortcut(.cancelAction)
            }
            List {
                ForEach(Array(model.clipboardHistory.enumerated()), id: \.offset) { _, item in
                    Button {
                        insert(item)
                    } label: {
                        Text(item)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(theme.text)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(minHeight: 300)
        }
        .padding(16)
        .frame(width: 560, height: 420)
        .background(theme.background)
        .onAppear {
            if let s = NSPasteboard.general.string(forType: .string), !s.isEmpty {
                if !model.clipboardHistory.contains(s) {
                    model.clipboardHistory.insert(s, at: 0)
                }
            }
        }
    }

    private func insert(_ text: String) {
        guard let ed = model.currentEditor else { return }
        ed.sci(SCI_BEGINUNDOACTION)
        _ = ed.sciStringLength(SCI_REPLACESEL, text)
        ed.sci(SCI_ENDUNDOACTION)
        model.refreshStatus()
    }
}

/// Notepad++ Window > Windows... dialog.
struct WindowsListView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let theme = model.theme
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Windows")
                    .font(.headline)
                Spacer()
                Button("Close") { model.showWindowsList = false }
                    .keyboardShortcut(.cancelAction)
            }
            List {
                ForEach(Array(model.documents.enumerated()), id: \.offset) { index, doc in
                    Button {
                        model.selectDocument(at: index)
                        model.showWindowsList = false
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: doc.isModified ? "circle.fill" : "doc")
                                .font(.system(size: 8))
                                .foregroundStyle(doc.isModified ? Color.red : theme.darkerText)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(doc.displayTitle())
                                    .font(.system(size: 12))
                                    .foregroundStyle(theme.text)
                                Text(doc.filePath ?? "Untitled")
                                    .font(.system(size: 10))
                                    .foregroundStyle(theme.disabledText)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            Text(doc.language.displayName)
                                .font(.system(size: 10))
                                .foregroundStyle(theme.disabledText)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(minHeight: 280)
        }
        .padding(16)
        .frame(width: 560, height: 400)
        .background(theme.background)
    }
}

/// Settings > Shortcut Mapper (reference sheet for shortcuts registered by the SwiftUI app).
struct ShortcutInfoView: View {
    @EnvironmentObject var model: AppModel

    private let shortcuts: [(String, String)] = [
        ("New", "⌘N"), ("Open...", "⌘O"), ("Save", "⌘S"), ("Save As...", "⇧⌘S"),
        ("Save All", "⌥⌘S"), ("Close", "⌘W"), ("Close All", "⇧⌘W"), ("Print...", "⌘P"),
        ("Undo", "⌘Z"), ("Redo", "⇧⌘Z"), ("Cut", "⌘X"), ("Copy", "⌘C"), ("Paste", "⌘V"),
        ("Select All", "⌘A"), ("Duplicate Current Line", "⌘D"), ("Delete Current Line", "⇧⌘L"),
        ("Transpose Line", "⌘T"), ("Join Lines", "⌘J"), ("Move Line Up", "⇧⌘↑"), ("Move Line Down", "⇧⌘↓"),
        ("Increase Indent", "⌘]"), ("Decrease Indent", "⌘["), ("Column Editor...", "⌥⌘C"),
        ("Single Line Comment/Uncomment", "⌘K"), ("Block Comment/Uncomment", "⇧⌘K"),
        ("UPPERCASE", "⇧⌘U"), ("lowercase", "⌘U"),
        ("Find...", "⌘F"), ("Replace...", "⌥⌘F"), ("Find in Files...", "⇧⌘F"),
        ("Find Next", "F3"), ("Find Previous", "⇧F3"), ("Go to Line...", "⌘G"),
        ("Go to Matching Brace", "⌘B"), ("Toggle Bookmark", "⌘F2"), ("Next Bookmark", "F2"),
        ("Previous Bookmark", "⇧F2"), ("Zoom In", "⌘="), ("Zoom Out", "⌘-"), ("Restore Default Zoom", "⌘0"),
        ("Preferences...", "⌘,"), ("Run...", "F5"), ("Start / Stop Recording", "⇧⌘R"),
        ("Playback", "⇧⌘P"), ("Next Document", "⌃Tab"), ("Previous Document", "⇧⌃Tab"),
    ]

    var body: some View {
        let theme = model.theme
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Shortcut Mapper")
                    .font(.headline)
                Spacer()
                Button("Close") { model.showShortcutInfo = false }
                    .keyboardShortcut(.cancelAction)
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.fixed(100))], alignment: .leading, spacing: 4) {
                    ForEach(Array(shortcuts.enumerated()), id: \.offset) { _, item in
                        Text(item.0)
                            .font(.system(size: 12))
                            .foregroundStyle(theme.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(item.1)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(theme.darkerText)
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 480, height: 480)
        .background(theme.background)
    }
}
