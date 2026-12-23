import SwiftUI
import AppKit

// MARK: - App entry point (SwiftUI App / Scene / Commands)

@main
struct NotepadApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel.shared

    var body: some Scene {
        Window(model.appDisplayName, id: "main") {
            MainView()
                .environmentObject(model)
                .onAppear {
                    model.bootstrap()
                    appDelegate.attach(model: model)
                }
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1180, height: 780)
        .commands {
            FileCommands(model: model)
            EditSearchCommands(model: model)
            ViewCommands(model: model)
            ToolsCommands(model: model)
        }
    }
}

// MARK: - App delegate (open files, termination, dock reopen)

private func removeEmptyViewMenu() {
    guard let mainMenu = NSApp.mainMenu else { return }
    for item in mainMenu.items {
        if item.title == "View", let submenu = item.submenu, submenu.items.isEmpty {
            mainMenu.removeItem(item)
            return
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private weak var model: AppModel?
    private var pendingPaths: [String] = []

    func attach(model: AppModel) {
        self.model = model
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let model = AppModel.shared
        self.model = model
        model.bootstrap()
        let args = Array(CommandLine.arguments.dropFirst())
        model.loadStartupFiles(commandLineArgs: args)
        for path in pendingPaths {
            _ = model.openPath(path)
        }
        pendingPaths.removeAll()
        NSApp.activate(ignoringOtherApps: true)
        removeEmptyViewMenu()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            removeEmptyViewMenu()
        }
        if CommandLine.arguments.contains("--self-test") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                let code = runSelfTest(AppModel.shared)
                exit(code)
            }
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        let model = self.model ?? AppModel.shared
        model.bootstrap()
        for url in urls where url.isFileURL {
            _ = model.open(url: url)
        }
    }

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        let model = self.model ?? AppModel.shared
        model.bootstrap()
        for file in filenames {
            _ = model.openPath(file)
        }
        sender.reply(toOpenOrPrint: .success)
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        return AppModel.shared.prepareForTermination() ? .terminateNow : .terminateCancel
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            NSApp.windows.first?.makeKeyAndOrderFront(nil)
        }
        return true
    }
}
