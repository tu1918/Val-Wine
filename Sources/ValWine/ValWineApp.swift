import AppKit
import Darwin
import SwiftUI

final class ValWineAppDelegate: NSObject, NSApplicationDelegate {
    weak var manager: WineContainerManager?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Finder-launched macOS .app defaults to RLIMIT_NOFILE=256, which starves Electron/Wine/DXMT.
        // Raise soft file-descriptor limit to 65536 (capped by system hard limit).
        var rl = rlimit()
        if getrlimit(RLIMIT_NOFILE, &rl) == 0 {
            let desired: rlim_t = 65536
            let target = min(desired, rl.rlim_max)
            if rl.rlim_cur < target {
                rl.rlim_cur = target
                _ = setrlimit(RLIMIT_NOFILE, &rl)
            }
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        manager?.cleanupOnAppExitSync()
    }
}

@main
struct ValWineApp: App {
    @NSApplicationDelegateAdaptor(ValWineAppDelegate.self) private var appDelegate
    @StateObject private var manager = WineContainerManager()

    var body: some Scene {
        WindowGroup("Val-Wine") {
            MainContentView(manager: manager)
                .onAppear {
                    appDelegate.manager = manager
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 960, height: 580)
        .commands {
            // Keep window UI clean — all lightweight container ops live in the macOS top menu bar
            CommandMenu("容器") {
                Button("打开设置与系统权限...") {
                    manager.refreshMacOSPermissionStates()
                    manager.showSettingsSheet = true
                }
                .keyboardShortcut(",", modifiers: [.command])

                Divider()

                Toggle(
                    "非原生比例拉伸 (WINE_FORCE_4_3)",
                    isOn: Binding(
                        get: { manager.state.force43Stretch },
                        set: { _ in manager.toggleForce43Stretch() }
                    )
                )

                Toggle(
                    "Metal HUD 性能监控",
                    isOn: Binding(
                        get: { manager.state.metalHUDEnabled },
                        set: { _ in manager.toggleMetalHUD() }
                    )
                )

                Button("检查运行时更新...") {
                    Task { await manager.checkForRuntimeUpdates(silent: false) }
                }
                .keyboardShortcut("u", modifiers: [.command])

                Divider()

                Button("打开独立容器目录") {
                    manager.openPrefixDirectory()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Button("打开独立配置目录") {
                    manager.openConfigDirectory()
                }

                Button("打开日志目录") {
                    manager.openLogsDirectory()
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])

                Divider()

                Button("手动选择启动器可执行文件...") {
                    manager.pickExistingLauncherViaPanel()
                }

                Button("重新运行安装引导") {
                    manager.rerunOnboarding()
                }

                Divider()

                Button("一键强制清理容器残留进程") {
                    manager.forceCleanContainerProcesses()
                }
                .keyboardShortcut("k", modifiers: [.command, .shift])
            }
        }
    }
}
