import Foundation
import Darwin

struct FindInFilesOptions {
    var query: String
    var filters: String
    var directory: String
    var matchCase: Bool
    var wholeWord: Bool
    var regex: Bool
    var recursive: Bool
}

struct FindInFilesOutcome {
    var results: [FindInFilesResult] = []
    var filesScanned = 0
    var filesMatched = 0
    var limitReached = false
    var cancelled = false
    var invalidRegex = false
}

/// Notepad++-style "Find in Files" implementation (recursive search with filename filters).
enum FindInFilesEngine {
    static let maxResults = 20000

    private static func decode(_ data: Data) -> String? {
        if data.count >= 3, data[0] == 0xEF, data[1] == 0xBB, data[2] == 0xBF {
            let body = data.dropFirst(3)
            return String(data: body, encoding: .utf8) ?? String(decoding: body, as: UTF8.self)
        }
        if data.count >= 2, data[0] == 0xFF, data[1] == 0xFE {
            let body = data.dropFirst(2)
            return String(data: body, encoding: .utf16LittleEndian) ?? String(decoding: body, as: UTF8.self)
        }
        if data.count >= 2, data[0] == 0xFE, data[1] == 0xFF {
            return String(data: data.dropFirst(2), encoding: .utf16BigEndian)
        }
        if let s = String(data: data, encoding: .utf8) { return s }
        if let s = String(data: data, encoding: .windowsCP1252) { return s }
        return String(data: data, encoding: .isoLatin1)
    }

    private static func isWordChar(_ ch: Character) -> Bool {
        ch.isLetter || ch.isNumber || ch == "_"
    }

    private static func firstMatch(line: String, query: String, regex: NSRegularExpression?, options: FindInFilesOptions) -> Int? {
        if let regex = regex {
            let nsRange = NSRange(line.startIndex..., in: line)
            guard let m = regex.firstMatch(in: line, options: [], range: nsRange),
                  let range = Range(m.range, in: line) else { return nil }
            return line.distance(from: line.startIndex, to: range.lowerBound) + 1
        }
        var searchStart = line.startIndex
        let compareOptions: String.CompareOptions = options.matchCase ? [] : [.caseInsensitive]
        while searchStart < line.endIndex {
            guard let r = line.range(of: query, options: compareOptions, range: searchStart..<line.endIndex) else {
                return nil
            }
            var ok = true
            if options.wholeWord {
                if r.lowerBound > line.startIndex {
                    let prev = line[line.index(before: r.lowerBound)]
                    if isWordChar(prev) { ok = false }
                }
                if ok && r.upperBound < line.endIndex {
                    let next = line[r.upperBound]
                    if isWordChar(next) { ok = false }
                }
            }
            if ok {
                return line.distance(from: line.startIndex, to: r.lowerBound) + 1
            }
            if r.lowerBound < r.upperBound {
                searchStart = r.upperBound
            } else if r.lowerBound < line.endIndex {
                searchStart = line.index(after: r.lowerBound)
            } else {
                return nil
            }
        }
        return nil
    }

    static func search(options: FindInFilesOptions, isCancelled: @escaping () -> Bool) -> FindInFilesOutcome {
        var outcome = FindInFilesOutcome()
        let query = options.query
        guard !query.isEmpty else { return outcome }
        let directory = (options.directory as NSString).expandingTildeInPath
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory, isDirectory: &isDir), isDir.boolValue else {
            return outcome
        }
        var regex: NSRegularExpression?
        if options.regex {
            var pattern = query
            if options.wholeWord { pattern = "(?<![\\w])(?:\(query))(?![\\w])" }
            let regexOptions: NSRegularExpression.Options = options.matchCase ? [] : [.caseInsensitive]
            do {
                regex = try NSRegularExpression(pattern: pattern, options: regexOptions)
            } catch {
                outcome.invalidRegex = true
                return outcome
            }
        }
        var patterns: [String] = []
        for p in options.filters.components(separatedBy: CharacterSet(charactersIn: ";, \t")) where !p.isEmpty {
            patterns.append(p)
        }
        let fm = FileManager.default
        var enumOptions: FileManager.DirectoryEnumerationOptions = [.skipsHiddenFiles, .skipsPackageDescendants]
        if !options.recursive { enumOptions.insert(.skipsSubdirectoryDescendants) }
        var matchedFiles = Set<String>()
        guard let enumerator = fm.enumerator(
            at: URL(fileURLWithPath: directory, isDirectory: true),
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: enumOptions,
            errorHandler: { _, _ in true }
        ) else { return outcome }

        for case let fileURL as URL in enumerator {
            if isCancelled() { outcome.cancelled = true; break }
            let name = fileURL.lastPathComponent
            if name.hasPrefix(".") { continue }
            guard let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                  values.isRegularFile == true else { continue }
            let nameMatches = patterns.isEmpty || patterns.contains { pat in
                if pat == "*.*" || pat == "*" { return true }
                return fnmatch(pat, name, FNM_CASEFOLD) == 0
            }
            if !nameMatches { continue }
            if let size = values.fileSize, size > 30 * 1024 * 1024 { continue }
            guard let data = try? Data(contentsOf: fileURL, options: .mappedIfSafe), !data.isEmpty else { continue }
            let headLen = min(data.count, 8192)
            if data.prefix(headLen).contains(0) { continue }
            outcome.filesScanned += 1
            guard let text = decode(data) else { continue }

            var lineNumber = 0
            var stop = false
            text.enumerateLines { line, stopEnum in
                lineNumber += 1
                if line.isEmpty { return }
                if let column = firstMatch(line: line, query: query, regex: regex, options: options) {
                    let snippet = line.count > 400 ? String(line.prefix(400)) + "..." : line
                    outcome.results.append(FindInFilesResult(file: fileURL.path, line: lineNumber, column: column, text: snippet))
                    matchedFiles.insert(fileURL.path)
                    if outcome.results.count >= maxResults {
                        outcome.limitReached = true
                        stopEnum = true
                        stop = true
                    }
                }
                if isCancelled() {
                    outcome.cancelled = true
                    stopEnum = true
                    stop = true
                }
            }
            if stop { break }
        }
        outcome.filesMatched = matchedFiles.count
        return outcome
    }
}
