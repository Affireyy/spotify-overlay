import AppKit
import Sparkle

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem?
    var settingsWindow: NSWindow?
    var overlayWindow: OverlayWindow?
    private var updater: SPUStandardUpdaterController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()
        setupOverlayWindow()
        SpotifyClient.shared.start()
        if Bundle.main.bundleURL.pathExtension == "app" {
            updater = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(checkForUpdates),
                                               name: Notification.Name("CheckForUpdates"), object: nil)
    }

    @objc private func checkForUpdates() {
        if let updater {
            updater.checkForUpdates(nil)
        } else {
            let alert = NSAlert()
            alert.messageText = "Updates require the packaged app"
            alert.informativeText = "Run Spotify Overlay from its app bundle to check for updates."
            alert.runModal()
        }
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem?.button {
            button.title = "🎵"
            button.action = #selector(statusBarMenuClicked)
            button.target = self
        }
    }

    @objc private func statusBarMenuClicked() {
        if let settingsWindow = settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            showSettings()
        }
    }

    private func showSettings() {
        let window = SettingsWindow()
        window.delegate = self
        window.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow = window
    }

    private func setupOverlayWindow() {
        let position = Settings.shared.position
        overlayWindow = OverlayWindow(initialPosition: position)
        overlayWindow?.makeKeyAndOrderFront(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            setupOverlayWindow()
        }
        return true
    }
}

extension AppDelegate: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === settingsWindow {
            settingsWindow = nil
        }
    }
}
