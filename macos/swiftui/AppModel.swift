import SwiftUI
import AppKit
import Combine

/// Central observable application model for the SwiftUI Notepad++ app.
final class AppModel: NSObject, ObservableObject {
    static let shared = AppModel()

    // MARK: Documents / UI state

    @Published var documents: [NppDocument] = []
    @Published var selectedIndex: Int = -1
    @Published var tabs: [TabItem] = []
    @Published var status = StatusModel()
    @Published var statusMessage = ""
    @Published var themeVersion = 0

    // Sheets / panels
    @Published var showFindReplace = false
    @Published var showFindInFiles = false
    @Published var showPreferences = false
    @Published var preferencesSection = 0
    @Published var findState = FindState()
    @Published var findStatus = ""
    @Published var activePanel: SidePanelKind? = nil
    @Published var workspaceRoot: URL? = nil
    @Published var monitoring = false
    @Published var tabColors: [ObjectIdentifier: Int] = [:]
    @Published var showCharacterPanel = false
    @Published var showClipboardHistory = false
    @Published var showWindowsList = false
    @Published var showShortcutInfo = false

    // Find in Files results (also drives "Next/Previous search result")
    @Published var lastSearchResults: [FindInFilesResult] = []
    @Published var lastSearchResultIndex = -1

    // Plugins
    @Published var pluginGroups: [PluginMenuGroup] = []

    var nextUntitled = 1
    private var bootstrapped = false
    private var messageClearWork: DispatchWorkItem?
    var pluginsLoadedFlag = false
    var beginSelectPos: Int? = nil
    var clipboardHistory: [String] = []
    var monitorTimer: Timer?
    private var lastModifiedSeen: [ObjectIdentifier: Date] = [:]

    var cfg: NppConfig { NppConfig.shared() }

    /// User-visible app name (App Store build is "Notepad Plus Plus", direct build is "Notepad++").
    var appDisplayName: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? "Notepad++"
    }

    private override init() {
        super.init()
        loadPluginsIfNeeded()
    }

    // MARK: Theme

    var theme: AppTheme { AppTheme.from(model: self) }
    var isDarkTheme: Bool { theme.isDark }

    // MARK: Computed

    var currentDocument: NppDocument? {
        if selectedIndex >= 0 && selectedIndex < documents.count { return documents[selectedIndex] }
        return documents.first
    }

    var currentEditor: NppEditor? { currentDocument?.editor }

    /// Mirrors Notepad_plus::setTitle(): "*<full path> - Notepad++".
    var windowTitle: String {
        guard let doc = currentDocument else { return appDisplayName }
        let short = UserDefaults.standard.bool(forKey: "ShortTitlebar")
        let name: String
        if short {
            name = doc.displayTitle()
        } else if let path = doc.filePath, !path.isEmpty {
            name = path
        } else {
            name = doc.displayTitle()
        }
        let prefix = doc.isModified ? "*" : ""
        return "\(prefix)\(name) - \(appDisplayName)"
    }

    var encodingNames: [String] { cfg.encodingNames() }
    var themeNames: [String] { cfg.themeNames }
    var recentFiles: [String] { cfg.recentFiles }

    var sortedLanguages: [NppLanguage] {
        cfg.languages
            .filter { $0.name != "ext" && $0.name != "normal" }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    var eolLabel: String {
        guard let doc = currentDocument else { return "Unix (LF)" }
        return eolName(doc.eolMode)
    }

    var currentEncoding: String { currentDocument?.encoding ?? "UTF-8" }
    var currentLanguageName: String { currentDocument?.language.name ?? "normal" }

    // MARK: Lifecycle

    func bootstrap() {
        guard !bootstrapped else { return }
        bootstrapped = true
        loadPluginsIfNeeded()
        if documents.isEmpty {
            let doc = makeUntitledDocument()
            documents.append(doc)
            selectedIndex = 0
        }
        refreshStatus()
        focusCurrentEditor()
    }

    func loadStartupFiles(commandLineArgs: [String]) {
#if MAS_BUILD
        // App Sandbox only grants access to files opened via LaunchServices / Open panels.
        return
#else
        var paths: [String] = []
        for arg in commandLineArgs {
            if arg.hasPrefix("-") { continue }
            if arg.hasSuffix(".app") { continue }
            if FileManager.default.fileExists(atPath: arg) && !paths.contains(arg) { paths.append(arg) }
        }
        if paths.isEmpty && cfg.rememberSession {
            paths = cfg.sessionFiles.filter { FileManager.default.fileExists(atPath: $0) }
        }
        for path in paths {
            _ = openPath(path)
        }
#endif
    }

    func focusCurrentEditor() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let editor = self.currentEditor else { return }
            editor.grabFocus()
        }
    }

    // MARK: Document helpers

    func makeUntitledDocument() -> NppDocument {
        let doc = NppDocument(untitledWith: nextUntitled)
        nextUntitled += 1
        doc.editor.delegate = self
        return doc
    }

    func selectDocument(at index: Int) {
        guard index >= 0 && index < documents.count else { return }
        selectedIndex = index
        refreshStatus()
        focusCurrentEditor()
    }

    func addDocument(_ doc: NppDocument, activate: Bool = true) {
        doc.editor.delegate = self
        documents.append(doc)
        if activate {
            selectedIndex = documents.count - 1
        }
        refreshStatus()
        focusCurrentEditor()
    }

    func newDocument() {
        let doc = makeUntitledDocument()
        addDocument(doc, activate: true)
    }

    func nextDocument() {
        guard documents.count > 1 else { return }
        selectDocument(at: (selectedIndex + 1) % documents.count)
    }

    func previousDocument() {
        guard documents.count > 1 else { return }
        let idx = selectedIndex - 1 < 0 ? documents.count - 1 : selectedIndex - 1
        selectDocument(at: idx)
    }

    // MARK: Status / tabs

    func rebuildTabs() {
        tabs = documents.map {
            TabItem(
                id: ObjectIdentifier($0),
                title: $0.displayTitle(),
                modified: $0.isModified,
                readOnly: $0.readOnly,
                colorIndex: tabColors[ObjectIdentifier($0)]
            )
        }
    }

    func refreshStatus() {
        guard let doc = currentDocument else {
            status = StatusModel()
            tabs = []
            return
        }
        let ed = doc.editor
        var s = StatusModel()
        s.line = Int(ed.currentLine())
        s.column = Int(ed.currentColumn())
        s.pos = ed.caretPosition() + 1
        let rawStart = ed.sci(SCI_GETSELECTIONSTART)
        let rawEnd = ed.sci(SCI_GETSELECTIONEND)
        let start = min(rawStart, rawEnd)
        let end = max(rawStart, rawEnd)
        if end > start {
            let cnt = ed.sci(SCI_COUNTCHARACTERS, w: start, l: end)
            s.selectionChars = cnt > 0 ? cnt : end - start
            let lineA = ed.sci(SCI_LINEFROMPOSITION, w: start)
            let lineB = ed.sci(SCI_LINEFROMPOSITION, w: end)
            s.selectionLines = lineB - lineA + 1
        }
        s.length = ed.sci(SCI_GETLENGTH)
        s.lines = Int(ed.lineCount())
        s.encoding = doc.encoding
        s.eol = eolName(doc.eolMode)
        s.overwrite = ed.sci(SCI_GETOVERTYPE) != 0
        s.language = doc.language.displayName
        s.docType = doc.language.longName
        status = s
        rebuildTabs()
    }

    func showMessage(_ message: String) {
        statusMessage = message
        messageClearWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.statusMessage = ""
        }
        messageClearWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0, execute: work)
    }

    func presentError(_ text: String, title: String? = nil) {
        let resolvedTitle = title ?? appDisplayName
        let alert = NSAlert()
        alert.messageText = resolvedTitle
        alert.informativeText = text
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    // MARK: Preferences

    func applyPreferencesToAll() {
        for doc in documents {
            doc.editor.applyPreferences()
            doc.editor.sci(SCI_SETEOLMODE, w: Int(doc.eolMode))
        }
        let level: NSWindow.Level = cfg.alwaysOnTop ? .floating : .normal
        for window in NSApp.windows {
            window.level = level
        }
        themeVersion += 1
        refreshStatus()
    }

    func applyThemeToAll() {
        for doc in documents {
            doc.editor.redoLanguageStyling()
            doc.editor.applyPreferences()
        }
        themeVersion += 1
        refreshStatus()
    }

    func openPreferences(section: Int) {
        preferencesSection = section
        showPreferences = true
    }

    func openStyleConfigurator() {
        preferencesSection = 1
        showPreferences = true
    }

    // MARK: Monitoring (View > Monitoring (tail -f))

    func setMonitoring(_ enabled: Bool) {
        monitoring = enabled
        monitorTimer?.invalidate()
        monitorTimer = nil
        if enabled {
            monitorTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                self?.checkMonitoredFiles()
            }
            showMessage("Monitoring (tail -f) enabled")
        } else {
            showMessage("Monitoring disabled")
        }
    }

    private func checkMonitoredFiles() {
        let fm = FileManager.default
        for doc in documents {
            guard !doc.isModified, let path = doc.filePath, !path.isEmpty else { continue }
            guard let attrs = try? fm.attributesOfItem(atPath: path),
                  let modDate = attrs[.modificationDate] as? Date else { continue }
            let key = ObjectIdentifier(doc)
            if let seen = lastModifiedSeen[key] {
                if modDate > seen {
                    lastModifiedSeen[key] = modDate
                    doc.isModified = false
                    _ = doc.loadPath(path)
                    if doc === currentDocument { refreshStatus() }
                }
            } else {
                lastModifiedSeen[key] = doc.fileModificationDate ?? modDate
            }
        }
    }

    // MARK: Session

    func saveSession() {
        guard cfg.rememberSession else { return }
        cfg.sessionFiles = documents.compactMap { doc in
            guard !doc.isUntitled, let path = doc.filePath, !path.isEmpty else { return nil }
            return path
        }
    }

    func prepareForTermination() -> Bool {
        for doc in documents {
            if !confirmClose(doc) { return false }
        }
        saveSession()
        return true
    }
}

// MARK: - NppEditorDelegate

extension AppModel: NppEditorDelegate {
    func editorDidUpdateUI(_ editor: NppEditor, updated: Int32) {
        if editor === currentEditor {
            refreshStatus()
        }
    }

    func editorDidModify(_ editor: NppEditor) {
        if let doc = editor.document {
            doc.isModified = true
        }
        if editor === currentEditor {
            refreshStatus()
        } else {
            rebuildTabs()
        }
    }

    func editor(_ editor: NppEditor, savePointChanged saved: Bool) {
        if let doc = editor.document {
            doc.isModified = !saved
        }
        if editor === currentEditor {
            refreshStatus()
        } else {
            rebuildTabs()
        }
    }

    func editor(_ editor: NppEditor, charAdded ch: Int32) {}

    func editor(_ editor: NppEditor, marginClicked margin: Int32, position: Int, modifiers: Int32) {}

    func editorZoomChanged(_ editor: NppEditor) {
        if editor === currentEditor {
            showMessage("Zoom: \(100 + Int(editor.zoom()) * 10)%")
        }
    }
}
