import SwiftUI
import AppKit

private final class SearchToken {
    var cancelled = false
}

/// SwiftUI Find in Files sheet.
struct FindInFilesView: View {
    @EnvironmentObject var model: AppModel

    @State private var query = ""
    @State private var filters = "*.*"
    @State private var directory = ""
    @State private var matchCase = false
    @State private var wholeWord = false
    @State private var regex = false
    @State private var recursive = true
    @State private var results: [FindInFilesResult] = []
    @State private var status = "Ready"
    @State private var isError = false
    @State private var isSearching = false
    @State private var token = SearchToken()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Find in Files")
                .font(.headline)

            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow {
                    Text("Find what:").gridColumnAlignment(.trailing)
                    TextField("Text or regular expression to search for", text: $query)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 600)
                }
                GridRow {
                    Text("Filters:")
                    TextField("*.txt;*.c;*.cpp", text: $filters)
                        .textFieldStyle(.roundedBorder)
                }
                GridRow {
                    Text("Directory:")
                    HStack(spacing: 8) {
                        TextField("/path/to/search", text: $directory)
                            .textFieldStyle(.roundedBorder)
                        Button("Browse...") { chooseDirectory() }
                    }
                }
            }

            HStack(spacing: 18) {
                Toggle("Match case", isOn: $matchCase)
                Toggle("Match whole word", isOn: $wholeWord)
                Toggle("Regular expression", isOn: $regex)
                Toggle("In all sub-folders", isOn: $recursive)
            }
            .toggleStyle(.checkbox)
            .font(.system(size: 12))

            HStack(spacing: 10) {
                Button("Find All") { runSearch() }
                    .disabled(isSearching)
                    .keyboardShortcut(.defaultAction)
                Button("Close") {
                    token.cancelled = true
                    model.showFindInFiles = false
                }
                .keyboardShortcut(.cancelAction)
                if isSearching {
                    ProgressView().controlSize(.small)
                }
                Text(status)
                    .font(.caption)
                    .foregroundStyle(isError ? Color.red : Color.secondary)
                    .lineLimit(1)
            }

            List(results) { result in
                HStack(spacing: 8) {
                    Text(result.file)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(width: 240, alignment: .leading)
                        .help(result.file)
                    Text("\(result.line)")
                        .frame(width: 46, alignment: .trailing)
                    Text("\(result.column)")
                        .frame(width: 36, alignment: .trailing)
                    Text(result.text)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.system(size: 11))
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { openResult(result) }
                .contextMenu {
                    Button("Open") { openResult(result) }
                }
            }
            .frame(minHeight: 280)
        }
        .padding(16)
        .frame(width: 840, height: 570)
        .onAppear {
            if directory.isEmpty {
                if let path = model.currentDocument?.filePath, !path.isEmpty {
                    directory = URL(fileURLWithPath: path).deletingLastPathComponent().path
                } else {
                    directory = NSHomeDirectory()
                }
            }
        }
        .onDisappear {
            token.cancelled = true
            isSearching = false
        }
    }

    private func chooseDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            directory = url.path
        }
    }

    private func openResult(_ result: FindInFilesResult) {
        token.cancelled = true
        model.showFindInFiles = false
        _ = model.open(path: result.file, line: result.line)
        model.currentEditor?.go(toLine: result.line, column: result.column)
        model.refreshStatus()
    }

    private func runSearch() {
        let options = FindInFilesOptions(
            query: query,
            filters: filters,
            directory: directory,
            matchCase: matchCase,
            wholeWord: wholeWord,
            regex: regex,
            recursive: recursive
        )
        guard !options.query.isEmpty else { NSSound.beep(); return }
        let dir = (options.directory as NSString).expandingTildeInPath
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: dir, isDirectory: &isDir), isDir.boolValue else {
            status = "Directory does not exist"
            isError = true
            NSSound.beep()
            return
        }
        token.cancelled = true
        let newToken = SearchToken()
        token = newToken
        isSearching = true
        isError = false
        status = "Searching..."
        results = []
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = FindInFilesEngine.search(options: options) { newToken.cancelled }
            DispatchQueue.main.async {
                guard !newToken.cancelled else { return }
                isSearching = false
                if outcome.invalidRegex {
                    isError = true
                    status = "Invalid regular expression"
                    NSSound.beep()
                    return
                }
                results = outcome.results
                model.lastSearchResults = outcome.results
                model.lastSearchResultIndex = -1
                isError = false
                if outcome.results.isEmpty {
                    status = "No matches found in \(outcome.filesScanned) files"
                    NSSound.beep()
                } else {
                    status = "\(outcome.results.count) matches in \(outcome.filesMatched) files (\(outcome.filesScanned) files searched)\(outcome.limitReached ? " - result limit reached" : "")"
                }
            }
        }
    }
}
