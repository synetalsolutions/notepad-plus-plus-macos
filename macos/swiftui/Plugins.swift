import SwiftUI
import AppKit
import Darwin

struct PluginMenuCommand: Identifiable {
    let id = UUID()
    let title: String
    let shortcut: String?
    let function: @convention(c) () -> Void
}

struct PluginMenuGroup: Identifiable {
    let id = UUID()
    let name: String
    let commands: [PluginMenuCommand]
}

// MARK: - Host API callbacks (C function pointers)

private func modelFromHandle(_ handle: UnsafeMutableRawPointer?) -> AppModel? {
    guard let handle else { return nil }
    return Unmanaged<AppModel>.fromOpaque(handle).takeUnretainedValue()
}

private func copyOutUTF8(_ string: String, _ out: UnsafeMutablePointer<CChar>?, _ outSize: Int32) -> Int32 {
    let bytes = Array(string.utf8)
    let needed = Int32(bytes.count + 1)
    if let out, outSize > 0 {
        let capacity = max(Int(outSize) - 1, 0)
        let n = min(bytes.count, capacity)
        if n > 0 {
            bytes.withUnsafeBytes { raw in
                if let base = raw.baseAddress {
                    memcpy(out, base, n)
                }
            }
        }
        out[n] = 0
    }
    return needed
}

private let gSendScintilla: @convention(c) (UnsafeMutableRawPointer?, UInt32, UInt, Int) -> Int = { handle, message, wParam, lParam in
    guard let model = modelFromHandle(handle), let editor = model.currentEditor else { return -1 }
    return editor.msg(message, wParam: wParam, lParam: lParam)
}

private let gGetCurrentText: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<CChar>?, Int32) -> Int32 = { handle, out, outSize in
    let text = modelFromHandle(handle)?.currentEditor?.text() ?? ""
    return copyOutUTF8(text, out, outSize)
}

private let gSetCurrentText: @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>?) -> Void = { handle, utf8 in
    guard let utf8, let model = modelFromHandle(handle), let editor = model.currentEditor else { return }
    editor.setText(String(cString: utf8))
}

private let gGetCurrentFilePath: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<CChar>?, Int32) -> Int32 = { handle, out, outSize in
    let path = modelFromHandle(handle)?.currentDocument?.filePath ?? ""
    return copyOutUTF8(path, out, outSize)
}

private let gGetCurrentFileName: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<CChar>?, Int32) -> Int32 = { handle, out, outSize in
    let name = modelFromHandle(handle)?.currentDocument?.displayTitle() ?? ""
    return copyOutUTF8(name, out, outSize)
}

private let gGetCurrentDirectory: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<CChar>?, Int32) -> Int32 = { handle, out, outSize in
    var dir = NSHomeDirectory()
    if let path = modelFromHandle(handle)?.currentDocument?.filePath, !path.isEmpty {
        dir = URL(fileURLWithPath: path).deletingLastPathComponent().path
    }
    return copyOutUTF8(dir, out, outSize)
}

private let gGetSelectionText: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<CChar>?, Int32) -> Int32 = { handle, out, outSize in
    guard let model = modelFromHandle(handle), let editor = model.currentEditor else {
        return copyOutUTF8("", out, outSize)
    }
    let rawStart = editor.sci(SCI_GETSELECTIONSTART)
    let rawEnd = editor.sci(SCI_GETSELECTIONEND)
    let start = min(rawStart, rawEnd)
    let end = max(rawStart, rawEnd)
    let sel = end > start ? editor.text(inRange: start, length: end - start) : ""
    return copyOutUTF8(sel, out, outSize)
}

private let gReplaceSelection: @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>?) -> Void = { handle, utf8 in
    guard let utf8, let model = modelFromHandle(handle), let editor = model.currentEditor else { return }
    editor.sci(SCI_BEGINUNDOACTION)
    _ = editor.sciStringLength(SCI_REPLACESEL, String(cString: utf8))
    editor.sci(SCI_ENDUNDOACTION)
}

private let gShowMessage: @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>?, UnsafePointer<CChar>?) -> Void = { _, titlePtr, messagePtr in
    let title = titlePtr.map { String(cString: $0) } ?? "Plugin"
    let message = messagePtr.map { String(cString: $0) } ?? ""
    let show = {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
    if Thread.isMainThread {
        show()
    } else {
        DispatchQueue.main.async(execute: show)
    }
}

private let gOpenFile: @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>?) -> Int32 = { handle, pathPtr in
    guard let pathPtr, let model = modelFromHandle(handle) else { return 0 }
    return model.openPath(String(cString: pathPtr)) ? 1 : 0
}

private let gHostVersionString: UnsafePointer<CChar> = {
    let hostName = (Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String) ?? "Notepad++"
    let dup = strdup("\(hostName) for macOS (SwiftUI + Scintilla/Lexilla)")!
    return UnsafePointer(dup)
}()

private let gGetHostVersion: @convention(c) () -> UnsafePointer<CChar>? = {
    return gHostVersionString
}

private let gHostAPI: UnsafePointer<NppMacHostAPI> = {
    let pointer = UnsafeMutablePointer<NppMacHostAPI>.allocate(capacity: 1)
    pointer.initialize(to: NppMacHostAPI(
        version: NPP_MAC_PLUGIN_API_VERSION,
        sendScintilla: gSendScintilla,
        getCurrentText: gGetCurrentText,
        setCurrentText: gSetCurrentText,
        getCurrentFilePath: gGetCurrentFilePath,
        getCurrentFileName: gGetCurrentFileName,
        getCurrentDirectory: gGetCurrentDirectory,
        getSelectionText: gGetSelectionText,
        replaceSelection: gReplaceSelection,
        showMessage: gShowMessage,
        openFile: gOpenFile,
        getHostVersion: gGetHostVersion
    ))
    return UnsafePointer(pointer)
}()

// MARK: - Plugin loading

extension AppModel {

    func loadPluginsIfNeeded() {
        guard !pluginsLoadedFlag else { return }
        pluginsLoadedFlag = true
        var groups: [PluginMenuGroup] = []
        var dirs: [URL] = []
        if let builtIn = Bundle.main.builtInPlugInsURL {
            dirs.append(builtIn)
        }
#if !MAS_BUILD
        dirs.append(AppPaths.userPluginsDirectory)
#endif
        for dir in dirs {
            guard let files = try? FileManager.default.contentsOfDirectory(
                at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { continue }
            let sorted = files.sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
            for file in sorted {
                let ext = file.pathExtension.lowercased()
                guard ext == "dylib" || ext == "bundle" else { continue }
                if let group = loadPlugin(at: file) {
                    groups.append(group)
                }
            }
        }
        pluginGroups = groups
    }

    private func loadPlugin(at url: URL) -> PluginMenuGroup? {
        guard let handle = dlopen(url.path, RTLD_NOW | RTLD_LOCAL) else {
            NSLog("Notepad++: cannot load plugin %@: %s", url.path, dlerror())
            return nil
        }
        typealias GetInfoFn = @convention(c) () -> UnsafePointer<NppMacPluginInfo>?
        guard let infoSym = dlsym(handle, "nppGetPluginInfo") else {
            NSLog("Notepad++: %@ does not export nppGetPluginInfo", url.path)
            dlclose(handle)
            return nil
        }
        let getInfo = unsafeBitCast(infoSym, to: GetInfoFn.self)
        guard let infoPtr = getInfo() else {
            dlclose(handle)
            return nil
        }
        let info = infoPtr.pointee
        guard let nameC = info.moduleName, let funcs = info.funcs, info.funcCount > 0 else {
            dlclose(handle)
            return nil
        }
        let name = String(cString: nameC)
        var commands: [PluginMenuCommand] = []
        for i in 0..<Int(info.funcCount) {
            let item = funcs[i]
            guard let titleC = item.itemName, let fn = item.pFunc else { continue }
            let title = String(cString: titleC)
            let shortcut = item.shortcut.map { String(cString: $0) }
            commands.append(PluginMenuCommand(title: title, shortcut: shortcut, function: fn))
        }
        typealias SetDataFn = @convention(c) (NppMacData) -> Void
        if let setDataSym = dlsym(handle, "nppSetData") {
            let setData = unsafeBitCast(setDataSym, to: SetDataFn.self)
            let opaque = Unmanaged.passUnretained(self).toOpaque()
            let data = NppMacData(
                nppHandle: opaque,
                scintillaMainHandle: opaque,
                scintillaSecondHandle: nil,
                host: gHostAPI
            )
            setData(data)
        }
        return PluginMenuGroup(name: name, commands: commands)
    }

    func invokePluginCommand(_ command: PluginMenuCommand) {
        command.function()
        refreshStatus()
    }

    func openPluginsFolderAction() {
#if MAS_BUILD
        if let builtIn = Bundle.main.builtInPlugInsURL {
            NSWorkspace.shared.open(builtIn)
        } else {
            showMessage("Plugins folder is inside the app bundle")
        }
#else
        NSWorkspace.shared.open(AppPaths.userPluginsDirectory)
#endif
    }

    func pluginInfoAction() {
        let alert = NSAlert()
        alert.messageText = "\(appDisplayName) for macOS - Plugins"
        alert.informativeText = """
        Native plugins are macOS dylibs (.dylib) placed in:
          ~/Library/Application Support/Notepad++/plugins/
          Notepad++.app/Contents/PlugIns/

        They use the NppMacPluginAPI (see macos/sdk/NppMacPluginAPI.h).
        Windows Notepad++ plugins are PE DLLs that call Win32 HWND APIs, so they cannot be loaded \
        natively on macOS; their source can be ported to this SDK.

        Built-in Tools > Mime Tools commands are always available.
        """
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
