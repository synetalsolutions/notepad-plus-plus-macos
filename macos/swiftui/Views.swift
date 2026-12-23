import SwiftUI
import AppKit

// MARK: - Window tuning (hidden title bar + dark chrome, like Notepad++ frame)

final class WindowTitleView: NSView {
    var titleText: String = ""
    var isDark: Bool = true

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        apply()
    }

    func apply() {
        guard let window = window else { return }
        if !titleText.isEmpty && window.title != titleText {
            window.title = titleText
        }
        window.tabbingMode = .disallowed
        window.backgroundColor = NSColor(calibratedWhite: isDark ? 0.125 : 0.94, alpha: 1)
        window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
    }
}

struct WindowConfigurator: NSViewRepresentable {
    let title: String
    let isDark: Bool

    func makeNSView(context: Context) -> WindowTitleView {
        let view = WindowTitleView()
        view.titleText = title
        view.isDark = isDark
        return view
    }

    func updateNSView(_ nsView: WindowTitleView, context: Context) {
        nsView.titleText = title
        nsView.isDark = isDark
        nsView.apply()
    }
}

// MARK: - Main window

struct MainView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            InWindowMenuBarView()
            ToolbarView()
            TabStripView()
            Divider().overlay(model.theme.edge.opacity(0.5))
            HStack(spacing: 0) {
                if let panel = model.activePanel {
                    SidePanelView(kind: panel)
                    Rectangle().fill(model.theme.edge.opacity(0.6)).frame(width: 1)
                }
                EditorHostView(editor: model.currentEditor)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            StatusBarView()
        }
        .background(model.theme.chromeBackground)
        .background(WindowConfigurator(title: model.windowTitle, isDark: model.isDarkTheme))
        .frame(minWidth: 720, minHeight: 460)
        .preferredColorScheme(model.isDarkTheme ? .dark : .light)
        .sheet(isPresented: $model.showFindReplace) {
            FindReplaceView().environmentObject(model)
        }
        .sheet(isPresented: $model.showFindInFiles) {
            FindInFilesView().environmentObject(model)
        }
        .sheet(isPresented: $model.showPreferences) {
            PreferencesView().environmentObject(model)
        }
        .sheet(isPresented: $model.showCharacterPanel) {
            CharacterPanelView().environmentObject(model)
        }
        .sheet(isPresented: $model.showClipboardHistory) {
            ClipboardHistoryView().environmentObject(model)
        }
        .sheet(isPresented: $model.showWindowsList) {
            WindowsListView().environmentObject(model)
        }
        .sheet(isPresented: $model.showShortcutInfo) {
            ShortcutInfoView().environmentObject(model)
        }
    }
}

// MARK: - In-window Notepad++ menu bar (repo: PowerEditor/src/Notepad_plus.rc)

struct InWindowMenuBarView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let theme = model.theme
        HStack(spacing: 0) {
            ForEach(Array(AppMenuSpec.root.enumerated()), id: \.offset) { _, node in
                if case .submenu(let title, let children) = node {
                    Menu {
                        MenuNodesView(nodes: children)
                            .environmentObject(model)
                    } label: {
                        Text(title)
                            .font(.system(size: 12))
                            .foregroundStyle(theme.text)
                            .padding(.horizontal, 7)
                            .frame(height: 23)
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                }
            }
            Spacer(minLength: 0)
        }
        .frame(height: 25)
        .background(theme.chromeBackground)
        .overlay(alignment: .bottom) {
            Rectangle().fill(theme.edge.opacity(0.55)).frame(height: 1)
        }
    }
}

struct MenuNodesView: View {
    @EnvironmentObject var model: AppModel
    let nodes: [AppMenuNode]

    var body: some View {
        ForEach(Array(nodes.enumerated()), id: \.offset) { _, node in
            MenuNodeView(node: node)
        }
    }
}

struct MenuNodeView: View {
    @EnvironmentObject var model: AppModel
    let node: AppMenuNode

    var body: some View {
        switch node {
        case .separator:
            Divider()
        case .item(let title, let cmd):
            if model.isCommandCheckable(cmd) {
                Toggle(title, isOn: Binding(
                    get: { model.isCommandChecked(cmd) },
                    set: { _ in model.perform(cmd) }
                ))
            } else {
                Button(title) { model.perform(cmd) }
                    .disabled(!model.isCommandEnabled(cmd))
            }
        case .submenu(let title, let children):
            switch title {
            case "Language":
                LanguageMenuView()
            case "Encoding":
                EncodingMenuView()
            case "Plugins":
                PluginsMenuView()
            default:
                Menu(title) {
                    MenuNodesView(nodes: children)
                }
            }
        case .customLanguage:
            LanguageMenuView()
        case .customEncoding:
            EncodingMenuView()
        case .customPlugins:
            PluginsMenuView()
        }
    }
}

struct LanguageMenuView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Button("None (Normal Text)") { model.selectLanguage(named: "normal") }
        Divider()
        ForEach(model.languageGroups, id: \.letter) { group in
            if group.letter.isEmpty {
                ForEach(group.languages, id: \.name) { lang in
                    Button(lang.displayName) { model.selectLanguage(named: lang.name) }
                }
            } else {
                Menu(group.letter) {
                    ForEach(group.languages, id: \.name) { lang in
                        Button(lang.displayName) { model.selectLanguage(named: lang.name) }
                    }
                }
            }
        }
        Divider()
        Menu("User Defined Language") {
            Button("Define your language...") { model.perform("IDM_LANG_USER_DLG") }
            Button("Open User Defined Language folder...") { model.perform("IDM_LANG_OPENUDLDIR") }
            Button("Notepad++ User Defined Languages Collection") { model.perform("IDM_LANG_UDLCOLLECTION_PROJECT_SITE") }
        }
        Button("User-Defined") { model.perform("IDM_LANG_USER") }
    }
}

struct EncodingMenuView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Button("ANSI") { model.setEncoding("ANSI") }
        Button("UTF-8") { model.setEncoding("UTF-8") }
        Button("UTF-8-BOM") { model.setEncoding("UTF-8-BOM") }
        Button("UTF-16 BE BOM") { model.setEncoding("UTF-16 BE BOM") }
        Button("UTF-16 LE BOM") { model.setEncoding("UTF-16 LE BOM") }
        Divider()
        Menu("Character sets") {
            ForEach(EncodingMenuData.groups, id: \.title) { group in
                Menu(group.title) {
                    ForEach(group.items, id: \.title) { item in
                        Button(item.title) { model.setEncoding(item.encoding) }
                    }
                }
            }
        }
        Divider()
        Button("Convert to ANSI") { model.setEncoding("ANSI") }
        Button("Convert to UTF-8") { model.setEncoding("UTF-8") }
        Button("Convert to UTF-8-BOM") { model.setEncoding("UTF-8-BOM") }
        Button("Convert to UTF-16 BE BOM") { model.setEncoding("UTF-16 BE BOM") }
        Button("Convert to UTF-16 LE BOM") { model.setEncoding("UTF-16 LE BOM") }
    }
}

struct PluginsMenuView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ForEach(model.pluginGroups) { group in
            Menu(group.name) {
                ForEach(group.commands) { cmd in
                    Button(cmd.title) { model.invokePluginCommand(cmd) }
                }
            }
        }
        if !model.pluginGroups.isEmpty { Divider() }
        Button("Open Plugins Folder...") { model.perform("IDM_SETTING_OPENPLUGINSDIR") }
        Button("About Plugin Support...") { model.pluginInfoAction() }
    }
}

// MARK: - Toolbar (PowerEditor/src/Notepad_plus.cpp toolBarIcons[])

enum AppIconLoader {
    private static var cache: [String: NSImage] = [:]

    static func image(named name: String) -> NSImage? {
        if let cached = cache[name] { return cached }
        let url = Bundle.main.resourceURL?
            .appendingPathComponent("Icons", isDirectory: true)
            .appendingPathComponent(name + ".png")
        guard let url = url, let image = NSImage(contentsOf: url) else { return nil }
        cache[name] = image
        return image
    }

    /// Loads a Mac Editor Icons template image (base + @2x) from Resources/Icons/Template.
    static func templateImage(named name: String) -> NSImage? {
        let key = "template:" + name
        if let cached = cache[key] { return cached }
        guard let baseURL = Bundle.main.resourceURL?
            .appendingPathComponent("Icons", isDirectory: true)
            .appendingPathComponent("Template", isDirectory: true)
            .appendingPathComponent(name + "Template.png") else { return nil }
        guard let image = NSImage(contentsOf: baseURL) else { return nil }
        let retinaURL = baseURL.deletingLastPathComponent().appendingPathComponent(name + "Template@2x.png")
        if let data = try? Data(contentsOf: retinaURL), let rep = NSBitmapImageRep(data: data) {
            rep.size = image.size
            image.addRepresentation(rep)
        }
        image.isTemplate = true
        cache[key] = image
        return image
    }
}

struct ToolbarView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let theme = model.theme
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(Array(ToolbarSpec.items.enumerated()), id: \.offset) { _, item in
                    switch item {
                    case .separator:
                        Rectangle()
                            .fill(theme.edge.opacity(0.55))
                            .frame(width: 1, height: 22)
                            .padding(.horizontal, 4)
                    case .button(let cmd, let title, let light, let lightDis, let dark, let darkDis):
                        ToolbarButtonView(cmd: cmd, title: title, light: light, lightDis: lightDis, dark: dark, darkDis: darkDis)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
        .frame(height: 34)
        .background(theme.toolbarBackground)
        .overlay(alignment: .bottom) {
            Rectangle().fill(theme.edge.opacity(0.35)).frame(height: 1)
        }
    }
}

struct ToolbarButtonView: View {
    @EnvironmentObject var model: AppModel
    let cmd: String
    let title: String
    let light: String
    let lightDis: String
    let dark: String
    let darkDis: String
    @State private var hovering = false

    var body: some View {
        let theme = model.theme
        let enabled = model.isCommandEnabled(cmd)
        let templateName = ToolbarTemplates.map[cmd]
        let iconName = theme.isDark
            ? (enabled ? dark : darkDis)
            : (enabled ? light : lightDis)
        let tint: Color = enabled ? theme.text : theme.disabledText
        Button {
            model.perform(cmd)
        } label: {
            Group {
                if let templateName = templateName,
                   let icon = AppIconLoader.templateImage(named: templateName) {
                    Image(nsImage: icon)
                        .renderingMode(.template)
                        .resizable()
                        .interpolation(.high)
                        .foregroundStyle(tint)
                        .frame(width: 22, height: 22)
                } else if let icon = AppIconLoader.image(named: iconName) {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 24, height: 24)
                } else {
                    Color.clear.frame(width: 24, height: 24)
                }
            }
            .frame(width: 30, height: 30)
            .background(hovering && enabled ? theme.hotBackground : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onHover { hovering = $0 }
        .help(title)
    }
}

// MARK: - Tab strip (TabBar.cpp drawItem)

struct TabStripView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let theme = model.theme
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(Array(model.tabs.enumerated()), id: \.element.id) { index, tab in
                        TabItemView(index: index, tab: tab)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(height: 30)
        .background(theme.tabInactiveBg)
    }
}

struct TabItemView: View {
    @EnvironmentObject var model: AppModel
    let index: Int
    let tab: TabItem
    @State private var hovered = false

    private var isSelected: Bool { model.selectedIndex == index }

    var body: some View {
        let theme = model.theme
        let bg: Color = {
            if let colorIndex = tab.colorIndex, let c = model.tabColor(colorIndex) { return c }
            return isSelected ? theme.tabActiveBg : (hovered ? theme.tabHoverBg : theme.tabInactiveBg)
        }()
        HStack(spacing: 5) {
            if tab.modified {
                if let icon = AppIconLoader.image(named: theme.isDark ? "tab_unsaved_dark" : "tab_unsaved_light") {
                    Image(nsImage: icon).resizable().interpolation(.high).frame(width: 14, height: 14)
                } else {
                    Circle().fill(Color(nsRGBHex: 0xE0A030)).frame(width: 6, height: 6)
                }
            } else if tab.readOnly {
                if let icon = AppIconLoader.image(named: theme.isDark ? "tab_readonly_dark" : "tab_readonly_light") {
                    Image(nsImage: icon).resizable().interpolation(.high).frame(width: 14, height: 14)
                }
            }
            Text(tab.title)
                .font(.system(size: 12))
                .foregroundStyle(isSelected ? theme.tabActiveText : theme.tabInactiveText)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: 170, alignment: .leading)
            if isSelected || hovered {
                Button {
                    model.closeDocument(at: index)
                } label: {
                    Group {
                        if let icon = AppIconLoader.image(named: (hovered
                            ? (theme.isDark ? "tab_close_hover_dark" : "tab_close_hover_light")
                            : (theme.isDark ? "tab_close_dark" : "tab_close_light"))) {
                            Image(nsImage: icon).resizable().interpolation(.high).frame(width: 14, height: 14)
                        } else {
                            Image(systemName: "xmark").font(.system(size: 8, weight: .bold))
                                .foregroundStyle(theme.darkerText)
                        }
                    }
                    .frame(width: 16, height: 16)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Close")
            } else {
                Color.clear.frame(width: 0, height: 16)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
        .frame(minWidth: 90, maxWidth: 240, alignment: .leading)
        .background(bg)
        .overlay(alignment: .top) {
            if isSelected && tab.colorIndex == nil {
                Rectangle().fill(theme.activeTopBar).frame(height: 4)
            }
        }
        .overlay(alignment: .trailing) {
            Rectangle().fill(theme.edge.opacity(isSelected ? 0.0 : 0.45)).frame(width: 1, height: 18)
        }
        .contentShape(Rectangle())
        .onTapGesture { model.selectDocument(at: index) }
        .onHover { hovered = $0 }
        .contextMenu {
            Button("Close") { model.closeDocument(at: index) }
            Button("Close Others") { model.closeOtherTabs(keeping: index) }
            Button("Close All to the Left") { model.closeTabsToLeft(of: index) }
            Button("Close All to the Right") { model.closeTabsToRight(of: index) }
            Button("Close All Unchanged") { model.closeUnchangedTabs() }
            Divider()
            Button("Copy Full File Path") {
                model.selectDocument(at: index)
                model.copyCurrentFilePath()
            }
            Button("Copy Current Filename") {
                model.selectDocument(at: index)
                model.perform("IDM_EDIT_FILENAMETOCLIP")
            }
            Button("Copy Current Dir. Path") {
                model.selectDocument(at: index)
                model.perform("IDM_EDIT_CURRENTDIRTOCLIP")
            }
            Divider()
            Button("Apply Color 1") { model.applyTabColor(1, at: index) }
            Button("Apply Color 2") { model.applyTabColor(2, at: index) }
            Button("Apply Color 3") { model.applyTabColor(3, at: index) }
            Button("Apply Color 4") { model.applyTabColor(4, at: index) }
            Button("Apply Color 5") { model.applyTabColor(5, at: index) }
            Button("Remove Color") { model.applyTabColor(nil, at: index) }
        }
        .help(tab.title)
    }
}

extension Color {
    init(nsRGBHex hex: Int) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }
}

// MARK: - Scintilla editor host (NSViewRepresentable)

struct EditorHostView: NSViewRepresentable {
    var editor: NppEditor?

    func makeNSView(context: Context) -> EditorContainerView {
        EditorContainerView()
    }

    func updateNSView(_ nsView: EditorContainerView, context: Context) {
        nsView.setEditor(editor)
    }
}

final class EditorContainerView: NSView {
    private weak var currentEditor: NppEditor?

    override var isFlipped: Bool { true }

    func setEditor(_ editor: NppEditor?) {
        guard let editor else { return }
        let view = editor.nsView()
        let color = NSColor(calibratedWhite: 0.247, alpha: 1) // placeholder until editor paints
        wantsLayer = true
        layer?.backgroundColor = color.cgColor
        if currentEditor === editor && view.superview === self {
            return
        }
        currentEditor?.nsView().removeFromSuperview()
        currentEditor = editor
        view.frame = bounds
        view.autoresizingMask = [.width, .height]
        addSubview(view)
        DispatchQueue.main.async { [weak editor] in
            editor?.grabFocus()
        }
    }

    override func layout() {
        super.layout()
        currentEditor?.nsView().frame = bounds
    }
}

// MARK: - Status bar (6 parts like Notepad_plus.cpp + StatusBar.cpp)

struct StatusBarView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let theme = model.theme
        let s = model.status
        GeometryReader { geo in
            let fixedBase: [CGFloat] = [220, 260, 110, 120, 45]
            let scale: CGFloat = geo.size.width >= 960 ? 1.0 : max(0.58, geo.size.width / 960.0)
            let fixed = fixedBase.map { $0 * scale }
            let docTypeWidth = max(80, geo.size.width - fixed.reduce(0, +))
            HStack(spacing: 0) {
                statusCell(model.statusMessage.isEmpty ? s.docType : model.statusMessage,
                           width: docTypeWidth, theme: theme)
                statusCell(s.lengthLine, width: fixed[0], theme: theme)
                statusCell(s.lnColLine, width: fixed[1], theme: theme)
                statusCell(s.eol, width: fixed[2], theme: theme)
                statusCell(s.encoding, width: fixed[3], theme: theme)
                statusCell(s.overwrite ? "OVR" : "INS", width: fixed[4], theme: theme, last: true)
            }
        }
        .frame(height: 24)
        .background(theme.statusBackground)
        .overlay(alignment: .top) {
            Rectangle().fill(theme.edge.opacity(0.55)).frame(height: 1)
        }
    }

    private func statusCell(_ text: String, width: CGFloat, theme: AppTheme, last: Bool = false) -> some View {
        ZStack(alignment: .leading) {
            (last ? theme.statusBackground : theme.statusBackground)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(theme.text)
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.horizontal, 6)
        }
        .frame(width: width, height: 24, alignment: .leading)
        .overlay(alignment: .trailing) {
            if !last {
                Rectangle().fill(theme.edge.opacity(0.5)).frame(width: 1, height: 16)
            }
        }
        .clipped()
    }
}

// MARK: - Side panels (Document List / Function List / Folder as Workspace / Document Map)

struct SidePanelView: View {
    @EnvironmentObject var model: AppModel
    let kind: SidePanelKind

    var body: some View {
        let theme = model.theme
        VStack(spacing: 0) {
            HStack {
                Text(kind.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.text)
                Spacer()
                Button { model.activePanel = nil } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(theme.darkerText)
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(theme.softerBackground)
            Rectangle().fill(theme.edge.opacity(0.5)).frame(height: 1)
            Group {
                switch kind {
                case .documentList: DocumentListView()
                case .functionList: FunctionListView()
                case .workspace: WorkspaceView()
                case .documentMap: DocumentMapView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 240)
        .background(theme.background)
    }
}

struct DocumentListView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let theme = model.theme
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(model.documents.enumerated()), id: \.offset) { index, doc in
                    Button {
                        model.selectDocument(at: index)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: doc.isUntitled ? "doc" : "doc.text")
                                .font(.system(size: 11))
                                .foregroundStyle(theme.darkerText)
                            Text(doc.displayTitle())
                                .font(.system(size: 12))
                                .foregroundStyle(model.selectedIndex == index ? theme.text : theme.darkerText)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer(minLength: 0)
                            if doc.isModified {
                                Circle().fill(Color.red).frame(width: 6, height: 6)
                            }
                        }
                        .padding(.horizontal, 8)
                        .frame(height: 24)
                        .background(model.selectedIndex == index ? theme.hotBackground : Color.clear)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct FunctionItem: Identifiable {
    let id = UUID()
    let name: String
    let line: Int
    let kind: String
}

struct FunctionListView: View {
    @EnvironmentObject var model: AppModel
    @State private var functions: [FunctionItem] = []

    var body: some View {
        let theme = model.theme
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if functions.isEmpty {
                    Text("No functions found")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.disabledText)
                        .padding(10)
                }
                ForEach(functions) { fn in
                    Button {
                        model.currentEditor?.go(toLine: fn.line, column: 1)
                        model.refreshStatus()
                        model.focusCurrentEditor()
                    } label: {
                        HStack(spacing: 5) {
                            Text(fn.kind)
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(theme.disabledText)
                                .frame(width: 22, alignment: .leading)
                            Text(fn.name)
                                .font(.system(size: 12))
                                .foregroundStyle(theme.text)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            Text("\(fn.line)")
                                .font(.system(size: 10))
                                .foregroundStyle(theme.disabledText)
                        }
                        .padding(.horizontal, 8)
                        .frame(height: 22)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .onAppear { refresh() }
        .onChange(of: model.selectedIndex) { _ in refresh() }
    }

    private func refresh() {
        guard let text = model.currentEditor?.text() else { functions = []; return }
        let patterns: [(String, String)] = [
            ("def", #"^\s*(?:async\s+)?def\s+([A-Za-z_][A-Za-z0-9_]*)\s*\("#),
            ("fn", #"^\s*(?:pub\s+)?(?:async\s+)?fn\s+([A-Za-z_][A-Za-z0-9_]*)"#),
            ("func", #"^\s*func\s+(?:\([^)]*\)\s*)?([A-Za-z_][A-Za-z0-9_]*)\s*\("#),
            ("cl", #"^\s*class\s+([A-Za-z_][A-Za-z0-9_]*)"#),
            ("fn", #"^\s*(?:public|private|protected|static|final|synchronized|\s)*[A-Za-z_][\w<>\[\],\s\*&:]*\s+([A-Za-z_][A-Za-z0-9_]*)\s*\([^;]*\)\s*(?:const\s*)?\{"#),
            ("fn", #"^\s*function\s+([A-Za-z_][A-Za-z0-9_]*)\s*\("#),
            ("fn", #"^\s*(?:local\s+)?function\s+([A-Za-z_][A-Za-z0-9_]*)"#),
            ("fn", #"^\s*([A-Za-z_][A-Za-z0-9_]*)\s*\(\)\s*\{"#),
            ("sec", #"^\s*(#{1,6})\s+(.+)$"#),
        ]
        var compiled: [(String, NSRegularExpression)] = []
        for (kind, pat) in patterns {
            if let re = try? NSRegularExpression(pattern: pat) { compiled.append((kind, re)) }
        }
        var found: [FunctionItem] = []
        let lines = text.components(separatedBy: .newlines)
        for (idx, line) in lines.enumerated() {
            if line.count > 300 || line.trimmingCharacters(in: .whitespaces).isEmpty { continue }
            let ns = line as NSString
            let range = NSRange(location: 0, length: ns.length)
            for (kind, re) in compiled {
                guard let m = re.firstMatch(in: line, options: [], range: range) else { continue }
                var nameRange = NSRange(location: 0, length: 0)
                switch kind {
                case "sec": nameRange = m.range(at: m.numberOfRanges > 2 ? 2 : 1)
                default:
                    if m.numberOfRanges > 1 { nameRange = m.range(at: 1) }
                }
                if nameRange.length > 0, let r = Range(nameRange, in: line) {
                    let name = String(line[r]).trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty {
                        found.append(FunctionItem(name: name, line: idx + 1, kind: kind == "sec" ? "#" : kind))
                    }
                    break
                }
            }
        }
        functions = found
    }
}

struct WorkspaceNode: Identifiable, Hashable {
    let id: String
    let name: String
    let isDirectory: Bool
    let children: [WorkspaceNode]?
}

struct WorkspaceView: View {
    @EnvironmentObject var model: AppModel
    @State private var rootNodes: [WorkspaceNode] = []

    var body: some View {
        let theme = model.theme
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Button("Choose Folder...") { chooseFolder() }
                    .controlSize(.small)
                Spacer()
                Button { reload() } label: { Image(systemName: "arrow.clockwise").font(.system(size: 10)) }
                    .buttonStyle(.plain)
                    .help("Reload")
            }
            .padding(6)
            Rectangle().fill(theme.edge.opacity(0.4)).frame(height: 1)
            if let root = model.workspaceRoot {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        OutlineGroup(rootNodes, children: \.children) { node in
                            HStack(spacing: 5) {
                                Image(systemName: node.isDirectory ? "folder" : "doc")
                                    .font(.system(size: 10))
                                    .foregroundStyle(theme.darkerText)
                                Text(node.name)
                                    .font(.system(size: 11))
                                    .foregroundStyle(theme.text)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 8)
                            .frame(height: 20)
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) {
                                if !node.isDirectory, let root = model.workspaceRoot {
                                    let url = root.appendingPathComponent(node.id)
                                    _ = model.open(url: url)
                                }
                            }
                        }
                    }
                }
                Text(root.path)
                    .font(.system(size: 9))
                    .foregroundStyle(theme.disabledText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(4)
            } else {
                Text("No folder opened as workspace")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.disabledText)
                    .padding(10)
                Spacer()
            }
        }
        .onAppear { reload() }
        .onChange(of: model.workspaceRoot) { _ in reload() }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            model.workspaceRoot = url
            model.activePanel = .workspace
            reload()
        }
    }

    private func reload() {
        guard let root = model.workspaceRoot else { rootNodes = []; return }
        rootNodes = buildNodes(root, base: root, depth: 0)
    }

    private func buildNodes(_ url: URL, base: URL, depth: Int) -> [WorkspaceNode] {
        guard depth < 4 else { return [] }
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else { return [] }
        var result: [WorkspaceNode] = []
        for item in items.sorted(by: { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }) {
            let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            let rel = item.path.replacingOccurrences(of: base.path + "/", with: "")
            if isDir {
                let children = buildNodes(item, base: base, depth: depth + 1)
                result.append(WorkspaceNode(id: rel, name: item.lastPathComponent, isDirectory: true, children: children.isEmpty ? nil : children))
            } else {
                result.append(WorkspaceNode(id: rel, name: item.lastPathComponent, isDirectory: false, children: nil))
            }
        }
        return result
    }
}

struct DocumentMapView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let theme = model.theme
        let currentLine = model.status.line
        let text = model.currentEditor?.text() ?? ""
        let lines = Array(text.components(separatedBy: .newlines).prefix(3000))
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { idx, line in
                        Text(line.isEmpty ? " " : line)
                            .font(.system(size: 5, design: .monospaced))
                            .foregroundStyle(idx + 1 == currentLine ? theme.activeTopBar : theme.darkerText.opacity(0.85))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                            .background(idx + 1 == currentLine ? theme.hotBackground : Color.clear)
                            .id(idx)
                            .onTapGesture {
                                model.currentEditor?.go(toLine: idx + 1, column: 1)
                                model.refreshStatus()
                                model.focusCurrentEditor()
                            }
                    }
                }
            }
            .onChange(of: model.status.line) { newLine in
                withAnimation { proxy.scrollTo(max(0, newLine - 1), anchor: .center) }
            }
        }
    }
}
