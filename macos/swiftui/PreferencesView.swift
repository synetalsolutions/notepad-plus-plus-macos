import SwiftUI
import AppKit

/// SwiftUI Preferences + Style Configurator sheet.
struct PreferencesView: View {
    @EnvironmentObject var model: AppModel

    private var cfg: NppConfig { NppConfig.shared() }

    private var fontChoices: [String] {
        var fonts = ["Menlo", "Monaco", "Courier", "Courier New", "Andale Mono", "Lucida Console",
                     "Consolas", "PT Mono", "SF Mono", "JetBrains Mono", "Fira Code",
                     "Source Code Pro", "DejaVu Sans Mono"]
        if !fonts.contains(cfg.defaultFontName) {
            fonts.insert(cfg.defaultFontName, at: 0)
        }
        return fonts
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $model.preferencesSection) {
                Text("General").tag(0)
                Text("Style Configurator").tag(1)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 24)
            .padding(.top, 14)
            .padding(.bottom, 10)

            Divider()

            ScrollView {
                Group {
                    if model.preferencesSection == 0 {
                        generalTab
                    } else {
                        styleTab
                    }
                }
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Divider()

            HStack {
                Text(model.preferencesSection == 0 ? "Preferences" : "Style Configurator")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Close") { model.showPreferences = false }
                    .keyboardShortcut(.cancelAction)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(12)
        }
        .frame(width: 580, height: 500)
    }

    // MARK: Bindings

    private func boolBinding(_ get: @escaping () -> Bool, _ set: @escaping (Bool) -> Void, refresh: @escaping () -> Void) -> Binding<Bool> {
        Binding(get: get, set: { value in
            set(value)
            refresh()
        })
    }

    private func applyPrefs() { model.applyPreferencesToAll() }
    private func applyTheme() { model.applyThemeToAll() }

    // MARK: General tab

    @ViewBuilder
    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Tab size:")
                Stepper("\(cfg.tabSize)", value: Binding(
                    get: { cfg.tabSize },
                    set: { cfg.tabSize = $0; applyPrefs() }
                ), in: 1...16)
                .frame(width: 110)
            }

            Toggle("Use spaces instead of tabs", isOn: boolBinding(
                { cfg.useSpacesInsteadOfTabs },
                { cfg.useSpacesInsteadOfTabs = $0 },
                refresh: applyPrefs))

            Divider()

            Toggle("Word wrap", isOn: boolBinding(
                { cfg.wordWrap }, { cfg.wordWrap = $0 }, refresh: applyPrefs))
            Toggle("Show line numbers", isOn: boolBinding(
                { cfg.showLineNumbers }, { cfg.showLineNumbers = $0 }, refresh: applyPrefs))
            Toggle("Show folding / symbol margin", isOn: boolBinding(
                { cfg.showSymbolMargin }, { cfg.showSymbolMargin = $0 }, refresh: applyPrefs))
            Toggle("Show whitespace and TAB characters", isOn: boolBinding(
                { cfg.showWhitespace }, { cfg.showWhitespace = $0 }, refresh: applyPrefs))
            Toggle("Show end of line characters", isOn: boolBinding(
                { cfg.showEOL }, { cfg.showEOL = $0 }, refresh: applyPrefs))

            Divider()

            Toggle("Enable auto-completion (API + document words)", isOn: boolBinding(
                { cfg.autoCompleteEnabled }, { cfg.autoCompleteEnabled = $0 }, refresh: applyPrefs))
            Toggle("Highlight other occurrences of selected word", isOn: boolBinding(
                { cfg.smartHighlighting }, { cfg.smartHighlighting = $0 }, refresh: applyPrefs))
            Toggle("Always on top", isOn: boolBinding(
                { cfg.alwaysOnTop }, { cfg.alwaysOnTop = $0 }, refresh: applyPrefs))
            Toggle("Remember open files for next launch (session)", isOn: boolBinding(
                { cfg.rememberSession }, { cfg.rememberSession = $0 }, refresh: applyPrefs))
            Toggle("Create a backup copy of files when saving", isOn: boolBinding(
                { cfg.backupOnSave }, { cfg.backupOnSave = $0 }, refresh: applyPrefs))
        }
        .font(.system(size: 13))
    }

    // MARK: Style Configurator tab

    private var previewColors: (fg: Color, bg: Color) {
        let styles = cfg.effectiveGlobalStyles()
        if let style = styles["Default Style"] {
            let fg = style.hasFg ? Color(nppRGB: Int(style.fgRGB)) : Color.primary
            let bg = style.hasBg ? Color(nppRGB: Int(style.bgRGB)) : Color(nsColor: .textBackgroundColor)
            return (fg, bg)
        }
        return (.primary, Color(nsColor: .textBackgroundColor))
    }

    @ViewBuilder
    private var styleTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Theme:")
                    .frame(width: 110, alignment: .trailing)
                Picker("Theme", selection: Binding(
                    get: { cfg.themeName },
                    set: { cfg.themeName = $0; applyTheme() }
                )) {
                    ForEach(cfg.themeNames, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                .labelsHidden()
                .frame(width: 240)
            }

            HStack {
                Text("Default font:")
                    .frame(width: 110, alignment: .trailing)
                Picker("Default font", selection: Binding(
                    get: { cfg.defaultFontName },
                    set: { cfg.defaultFontName = $0; applyTheme() }
                )) {
                    ForEach(fontChoices, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                .labelsHidden()
                .frame(width: 240)
            }

            HStack {
                Text("Font size:")
                    .frame(width: 110, alignment: .trailing)
                Picker("Font size", selection: Binding(
                    get: { cfg.defaultFontSize },
                    set: { cfg.defaultFontSize = $0; applyTheme() }
                )) {
                    ForEach(8...32, id: \.self) { size in
                        Text("\(size)").tag(size)
                    }
                }
                .labelsHidden()
                .frame(width: 100)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Preview")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("""
                // Notepad++ for macOS
                #include <stdio.h>
                int main(void) {
                    printf("Hello from Scintilla + Lexilla!\\n");
                    return 0;
                }
                """)
                .font(.custom(cfg.defaultFontName, size: CGFloat(max(8, cfg.defaultFontSize))))
                .foregroundColor(previewColors.fg)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(previewColors.bg)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(nsColor: .separatorColor)))
                .clipShape(RoundedRectangle(cornerRadius: 4))
            }

            Text("Themes are loaded from Notepad++'s original theme files (Monokai, Solarized, Zenburn, ...). Language styles, keywords and colours come from langs.model.xml and stylers.model.xml shipped with Notepad++, applied on top of the Scintilla/Lexilla engine.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
