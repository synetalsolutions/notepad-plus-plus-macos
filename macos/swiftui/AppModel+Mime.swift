import SwiftUI
import AppKit
import CryptoKit

extension AppModel {

    // MARK: Selection transform helpers

    @discardableResult
    func transformSelectionText(label: String, _ transform: (String) -> String?) -> Bool {
        guard let ed = currentEditor else { return false }
        let (start, end) = sortedSelection(ed)
        guard end > start else {
            showMessage("Select text first for \(label)")
            NSSound.beep()
            return false
        }
        let input = ed.text(inRange: start, length: end - start)
        guard let result = transform(input) else {
            showMessage("\(label) failed: input is not valid")
            NSSound.beep()
            return false
        }
        ed.sci(SCI_BEGINUNDOACTION)
        ed.sci(SCI_SETSEL, w: start, l: end)
        _ = ed.sciStringLength(SCI_REPLACESEL, result)
        ed.sci(SCI_ENDUNDOACTION)
        let newEnd = start + result.utf8.count
        ed.sci(SCI_SETSEL, w: start, l: newEnd)
        refreshStatus()
        showMessage("\(label): done")
        return true
    }

    // MARK: Encoding transforms

    static func base64Encode(_ s: String) -> String? {
        Data(s.utf8).base64EncodedString()
    }

    static func base64Decode(_ s: String) -> String? {
        var clean = s
        for token in ["\r", "\n", " ", "\t"] {
            clean = clean.replacingOccurrences(of: token, with: "")
        }
        guard let data = Data(base64Encoded: clean, options: [.ignoreUnknownCharacters]) else { return nil }
        if let str = String(data: data, encoding: .utf8) { return str }
        if let str = String(data: data, encoding: .isoLatin1) { return str }
        return clean.isEmpty ? "" : nil
    }

    static func urlEncode(_ s: String) -> String {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    static func urlDecode(_ s: String) -> String {
        s.removingPercentEncoding ?? s
    }

    static func hexEncode(_ s: String) -> String {
        Data(s.utf8).map { String(format: "%02x", $0) }.joined()
    }

    static func hexDecode(_ s: String) -> String? {
        var chars: [Character] = []
        for ch in s {
            if ch == " " || ch == "\t" || ch == "\n" || ch == "\r" { continue }
            chars.append(ch)
        }
        if chars.count >= 2 && chars[0] == "0" && (chars[1] == "x" || chars[1] == "X") {
            chars.removeFirst(2)
        }
        guard chars.count % 2 == 0 else { return nil }
        var bytes: [UInt8] = []
        var i = 0
        while i + 1 < chars.count {
            guard let hi = chars[i].hexDigitValue, let lo = chars[i + 1].hexDigitValue else { return nil }
            bytes.append(UInt8((hi << 4) | lo))
            i += 2
        }
        let data = Data(bytes)
        if let str = String(data: data, encoding: .utf8) { return str }
        if let str = String(data: data, encoding: .isoLatin1) { return str }
        return nil
    }

    func mimeBase64EncodeAction() { transformSelectionText(label: "Base64 Encode", AppModel.base64Encode) }
    func mimeBase64DecodeAction() { transformSelectionText(label: "Base64 Decode", AppModel.base64Decode) }
    func mimeURLEncodeAction() { transformSelectionText(label: "URL Encode", AppModel.urlEncode) }
    func mimeURLDecodeAction() { transformSelectionText(label: "URL Decode", AppModel.urlDecode) }
    func mimeHexEncodeAction() { transformSelectionText(label: "Hex Encode", AppModel.hexEncode) }
    func mimeHexDecodeAction() { transformSelectionText(label: "Hex Decode", AppModel.hexDecode) }

    // MARK: Hashes

    private func runHash(kind: String, digest: (Data) -> [UInt8]) {
        guard let ed = currentEditor else { return }
        let (start, end) = sortedSelection(ed)
        let input: String
        let scope: String
        if end > start {
            input = ed.text(inRange: start, length: end - start)
            scope = "selection"
        } else {
            input = ed.text()
            scope = "document"
        }
        let hex = digest(Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(hex, forType: .string)
        let alert = NSAlert()
        alert.messageText = "\(kind) hash of \(scope)"
        alert.informativeText = "\(hex)\n\n(copied to clipboard)"
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    func mimeMD5Action() {
        runHash(kind: "MD5") { Array(Insecure.MD5.hash(data: $0)) }
    }

    func mimeSHA1Action() {
        runHash(kind: "SHA-1") { Array(Insecure.SHA1.hash(data: $0)) }
    }

    func mimeSHA256Action() {
        runHash(kind: "SHA-256") { Array(SHA256.hash(data: $0)) }
    }
}
