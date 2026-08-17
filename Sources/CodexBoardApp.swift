import AppKit
import SwiftUI

@main
struct CodexBoardApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        // This is intentionally a single Window rather than a WindowGroup.
        // The menu-bar command should reveal the existing main window, not
        // create another copy every time it is selected.
        Window("ink Macintosh", id: "main") {
            ContentView(codexAuth: model.codexAuth)
                .environmentObject(model)
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .newItem) { }
            CommandGroup(replacing: .undoRedo) {
                Button("撤销") {
                    model.undo()
                }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(!model.canUndo)

                Button("重做") {
                    model.redo()
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!model.canRedo)
            }
            CommandMenu("ink Macintosh") {
                Button("立即推送") { model.performUpdate(manual: true) }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
                Button("导出 BMP") { model.exportPreview() }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
            }
        }

        MenuBarExtra {
            CodexBoardMenu(codexAuth: model.codexAuth)
                .environmentObject(model)
        } label: {
            Image(systemName: model.isSending ? "arrow.triangle.2.circlepath" : "chart.bar.fill")
        }
        .menuBarExtraStyle(.menu)
    }
}

private struct CodexBoardMenu: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var codexAuth: CodexAppServerController
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("显示 ink Macintosh") {
            showMainWindow()
        }

        Divider()

        Text(model.isAuthorized ? "Codex 剩余：\(model.usage.displayRemaining)" : "Codex 尚未授权")
        Text(model.statusMessage)
            .foregroundStyle(.secondary)

        Button("立即刷新并推送") {
            refreshAndPush()
        }
        .disabled(model.isSending || codexAuth.isLoading)

        Toggle("每 \(model.refreshMinutes) 分钟自动刷新", isOn: Binding(
            get: { model.autoRefresh },
            set: {
                model.autoRefresh = $0
                model.persistSettings()
            }
        ))

        Divider()

        Button("隐藏主窗口（后台运行）") {
            NSApp.hide(nil)
        }

        Button("退出 ink Macintosh") {
            NSApplication.shared.terminate(nil)
        }
    }

    private func showMainWindow() {
        if let existingWindow = NSApp.windows.first(where: { $0.title == "ink Macintosh" }) {
            NSApp.unhide(nil)
            NSApp.activate(ignoringOtherApps: true)
            existingWindow.orderFrontRegardless()
            existingWindow.makeKey()
            return
        }

        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            guard let window = NSApp.windows.first(where: { $0.title == "ink Macintosh" }) else { return }
            window.orderFrontRegardless()
            window.makeKey()
        }
    }

    private func refreshAndPush() {
        codexAuth.refreshUsage { result in
            switch result {
            case .success(let snapshot):
                model.applyUsage(snapshot)
                model.performUpdate(manual: true)
            case .failure(let error):
                model.lastError = "Codex 用量刷新失败：\(error.localizedDescription)"
            }
        }
    }
}
