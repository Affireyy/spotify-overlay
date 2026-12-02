import AppKit
import Sparkle

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var statusItem: NSStatusItem?
    var overlayWindow: OverlayWindow?
    private var clientIDWindow: ClientIDWindow?
    private var updater: SPUStandardUpdaterController?
    private let statusMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let hideMenuItem = NSMenuItem(title: "Hide Overlay", action: #selector(toggleOverlay), keyEquivalent: "")
    private let hideWhenNotPlayingMenuItem = NSMenuItem(title: "Hide When Nothing Is Playing", action: #selector(toggleHideWhenNotPlaying), keyEquivalent: "")
    private let hideSpotifyLogoMenuItem = NSMenuItem(title: "Hide Spotify Logo", action: #selector(toggleSpotifyLogo), keyEquivalent: "")
    private let openTrackMenuItem = NSMenuItem(title: "Open Track in Spotify", action: #selector(openTrack), keyEquivalent: "")
    private var positionItems: [WindowPosition: NSMenuItem] = [:]
    private var sliderViews: [MenuSliderView] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        installEditingMenu()
        setupMenuBar()
        setupOverlayWindow()
        SpotifyClient.shared.start()
        if Bundle.main.bundleURL.pathExtension == "app" {
            updater = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(updateOverlayVisibility),
                                               name: NSNotification.Name("OverlayVisibilityChanged"), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(updateOverlayVisibility),
                                               name: SpotifyClient.changed, object: nil)
    }

    func installEditingMenu() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        appItem.submenu = NSMenu(title: "Spotify Overlay")
        mainMenu.addItem(appItem)
        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)
        NSApp.mainMenu = mainMenu
    }

    private func setupMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item
        guard let button = item.button,
              let iconURL = Bundle.module.url(forResource: "OverlayIcon", withExtension: "png"),
              let icon = NSImage(contentsOf: iconURL) else {
            NSLog("Could not load the menu bar icon.")
            item.button?.title = "Spotify Overlay"
            item.menu = makeStatusMenu()
            return
        }
        icon.size = NSSize(width: 20, height: 20)
        icon.isTemplate = false
        button.image = icon
        button.imagePosition = .imageOnly
        button.setAccessibilityLabel("Spotify Overlay")
        item.menu = makeStatusMenu()
    }

    func makeStatusMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)
        menu.addItem(menuItem("Set Spotify Client ID...", action: #selector(showClientIDWindow)))
        menu.addItem(menuItem("Disconnect Spotify", action: #selector(disconnectSpotify)))
        openTrackMenuItem.target = self
        menu.addItem(openTrackMenuItem)
        menu.addItem(.separator())
        hideMenuItem.target = self
        menu.addItem(hideMenuItem)
        hideWhenNotPlayingMenuItem.target = self
        menu.addItem(hideWhenNotPlayingMenuItem)
        hideSpotifyLogoMenuItem.target = self
        menu.addItem(hideSpotifyLogoMenuItem)

        let positionItem = NSMenuItem(title: "Position", action: nil, keyEquivalent: "")
        let positionMenu = NSMenu(title: "Position")
        positionMenu.autoenablesItems = false
        positionItems.removeAll()
        for (index, position) in WindowPosition.allCases.enumerated() {
            let item = menuItem(position.displayName, action: #selector(positionChanged(_:)))
            item.tag = index
            positionMenu.addItem(item)
            positionItems[position] = item
        }
        positionItem.submenu = positionMenu
        menu.addItem(positionItem)
        menu.addItem(.separator())

        sliderViews = [
            MenuSliderView(title: "Opacity", suffix: "%", range: 10...100,
                           target: self, action: #selector(opacityChanged(_:))),
            MenuSliderView(title: "Border Thickness", suffix: "px", range: 0...8,
                           target: self, action: #selector(borderThicknessChanged(_:))),
            MenuSliderView(title: "Font Size", suffix: "pt", range: 8...20,
                           target: self, action: #selector(fontSizeChanged(_:)))
        ]
        for sliderView in sliderViews {
            let item = NSMenuItem()
            item.view = sliderView
            menu.addItem(item)
        }
        menu.addItem(.separator())
        menu.addItem(menuItem("Check for Updates...", action: #selector(checkForUpdates)))
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let versionItem = NSMenuItem(title: version.map { "Version \($0)" } ?? "Version unavailable",
                                     action: nil, keyEquivalent: "")
        versionItem.isEnabled = false
        menu.addItem(versionItem)
        menu.addItem(menuItem("Quit Spotify Overlay", action: #selector(quit)))
        updateMenu()
        return menu
    }

    private func menuItem(_ title: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    func menuWillOpen(_ menu: NSMenu) {
        updateMenu()
    }

    private func updateMenu() {
        statusMenuItem.title = SpotifyClient.shared.status
        openTrackMenuItem.isEnabled = SpotifyClient.shared.playback?.item?.external_urls.spotify != nil
        hideMenuItem.state = Settings.shared.overlayHidden ? .on : .off
        hideWhenNotPlayingMenuItem.state = Settings.shared.hideWhenNotPlaying ? .on : .off
        hideSpotifyLogoMenuItem.state = Settings.shared.spotifyLogoHidden ? .on : .off
        for (position, item) in positionItems {
            item.state = position == Settings.shared.position ? .on : .off
        }
        guard sliderViews.count == 3 else { return }
        sliderViews[0].value = Settings.shared.transparency
        sliderViews[1].value = Settings.shared.borderThickness
        sliderViews[2].value = Settings.shared.fontSize
    }

    @objc private func showClientIDWindow() {
        if clientIDWindow == nil {
            let window = ClientIDWindow(clientID: SpotifyClient.shared.clientID) { clientID in
                SpotifyClient.shared.connect(clientID: clientID)
            }
            window.delegate = self
            clientIDWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        clientIDWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func disconnectSpotify() {
        SpotifyClient.shared.disconnect()
    }

    @objc private func openTrack() {
        guard let url = SpotifyClient.shared.playback?.item?.external_urls.spotify else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func toggleOverlay() {
        Settings.shared.overlayHidden.toggle()
        updateOverlayVisibility()
        updateMenu()
    }

    @objc private func toggleSpotifyLogo() {
        Settings.shared.spotifyLogoHidden.toggle()
        updateMenu()
    }

    @objc private func toggleHideWhenNotPlaying() {
        Settings.shared.hideWhenNotPlaying.toggle()
        updateOverlayVisibility()
        updateMenu()
    }

    @objc private func updateOverlayVisibility() {
        applyOverlayVisibility(playback: SpotifyClient.shared.playback)
    }

    func applyOverlayVisibility(playback: SpotifyPlayback?) {
        let isPlaying = playback?.is_playing == true && playback?.item != nil
        let hidden = Settings.shared.overlayHidden || (Settings.shared.hideWhenNotPlaying && !isPlaying)
        guard let overlayWindow else { return }
        if hidden && overlayWindow.isVisible {
            overlayWindow.orderOut(nil)
        } else if !hidden && !overlayWindow.isVisible {
            overlayWindow.orderFrontRegardless()
        }
    }

    @objc private func positionChanged(_ sender: NSMenuItem) {
        guard WindowPosition.allCases.indices.contains(sender.tag) else { return }
        Settings.shared.position = WindowPosition.allCases[sender.tag]
        updateMenu()
    }

    @objc private func opacityChanged(_ sender: NSSlider) {
        Settings.shared.transparency = Int(sender.doubleValue.rounded())
        updateMenu()
    }

    @objc private func borderThicknessChanged(_ sender: NSSlider) {
        Settings.shared.borderThickness = Int(sender.doubleValue.rounded())
        updateMenu()
    }

    @objc private func fontSizeChanged(_ sender: NSSlider) {
        Settings.shared.fontSize = Int(sender.doubleValue.rounded())
        updateMenu()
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

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func setupOverlayWindow() {
        overlayWindow = OverlayWindow(initialPosition: Settings.shared.position)
        updateOverlayVisibility()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if overlayWindow == nil {
            setupOverlayWindow()
        } else {
            updateOverlayVisibility()
        }
        return true
    }
}

extension AppDelegate: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === clientIDWindow {
            clientIDWindow = nil
        }
    }
}

private final class MenuSliderView: NSView {
    private let titleLabel = NSTextField(labelWithString: "")
    private let slider: NSSlider
    private let title: String
    private let suffix: String

    init(title: String, suffix: String, range: ClosedRange<Int>, target: AnyObject, action: Selector) {
        self.title = title
        self.suffix = suffix
        slider = NSSlider(value: Double(range.lowerBound), minValue: Double(range.lowerBound),
                          maxValue: Double(range.upperBound), target: target, action: action)
        super.init(frame: NSRect(x: 0, y: 0, width: 250, height: 48))
        titleLabel.frame = NSRect(x: 16, y: 26, width: 220, height: 18)
        slider.frame = NSRect(x: 16, y: 4, width: 218, height: 20)
        slider.isContinuous = true
        slider.setAccessibilityLabel(title)
        addSubview(titleLabel)
        addSubview(slider)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var value: Int {
        get { Int(slider.doubleValue.rounded()) }
        set {
            slider.doubleValue = Double(newValue)
            titleLabel.stringValue = "\(title): \(newValue)\(suffix)"
        }
    }
}
