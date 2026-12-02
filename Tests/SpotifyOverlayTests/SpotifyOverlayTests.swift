import Foundation
import AppKit
import Testing
@testable import SpotifyOverlay

private func playback(playing: Bool, progress: Int, duration: Int) throws -> SpotifyPlayback {
    let json = """
    {"is_playing": \(playing), "progress_ms": \(progress), "item": {
      "name": "Example", "artists": [{"name": "Artist"}],
      "album": {"images": []}, "duration_ms": \(duration),
      "external_urls": {"spotify": "https://open.spotify.com/track/example"}
    }}
    """
    return try JSONDecoder().decode(SpotifyPlayback.self, from: Data(json.utf8))
}

@Test func playbackProgressAdvancesAndClamps() throws {
    let sample = Date(timeIntervalSince1970: 100)
    let track = try playback(playing: true, progress: 5000, duration: 7000)
    #expect(track.item?.artists.first?.name == "Artist")
    #expect(track.progress(at: sample.addingTimeInterval(1), sampledAt: sample) == 6000)
    #expect(track.progress(at: sample.addingTimeInterval(10), sampledAt: sample) == 7000)
    #expect(track.progress(at: sample.addingTimeInterval(-1), sampledAt: sample) == 5000)
}

@Test func pausedPlaybackDoesNotAdvance() throws {
    let sample = Date(timeIntervalSince1970: 100)
    let track = try playback(playing: false, progress: 5000, duration: 10000)
    #expect(track.progress(at: sample.addingTimeInterval(5), sampledAt: sample) == 5000)
}

@Test func missingTrackHasNoProgress() throws {
    let data = Data(#"{"item":null,"progress_ms":null,"is_playing":false}"#.utf8)
    let result = try JSONDecoder().decode(SpotifyPlayback.self, from: data)
    #expect(result.progress(at: Date(), sampledAt: Date()) == 0)
}

@Test @MainActor func menuContainsSettingsAndTogglesOverlay() throws {
    _ = NSApplication.shared
    let defaults = UserDefaults.standard
    let keys = ["overlayHidden", "hideWhenNotPlaying", "spotifyLogoHidden", "windowPosition", "transparency", "borderThickness", "fontSize"]
    let originals = keys.map { defaults.object(forKey: $0) }
    defer {
        for (key, original) in zip(keys, originals) {
            if let original { defaults.set(original, forKey: key) }
            else { defaults.removeObject(forKey: key) }
        }
    }
    Settings.shared.overlayHidden = false
    Settings.shared.hideWhenNotPlaying = false
    defaults.removeObject(forKey: "spotifyLogoHidden")
    #expect(!Settings.shared.spotifyLogoHidden)
    let delegate = AppDelegate()
    let window = OverlayWindow(initialPosition: .bottomRight)
    window.isReleasedWhenClosed = false
    defer { window.orderOut(nil) }
    #expect(window.ignoresMouseEvents)
    delegate.overlayWindow = window
    window.orderFrontRegardless()
    let menu = delegate.makeStatusMenu()
    let hide = try #require(menu.items.first { $0.title == "Hide Overlay" })
    let action = try #require(hide.action)
    #expect(menu.items.contains { $0.title == "Set Spotify Client ID..." })
    let updateIndex = try #require(menu.items.firstIndex { $0.title == "Check for Updates..." })
    let versionItem = menu.items[updateIndex + 1]
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    #expect(versionItem.title == (version.map { "Version \($0)" } ?? "Version unavailable"))
    #expect(!versionItem.isEnabled)
    #expect(menu.items.contains { $0.title == "Open Track in Spotify" })
    #expect(menu.items.first { $0.title == "Position" }?.submenu?.items.count == 7)
    #expect(menu.items.compactMap(\.view).count == 3)
    #expect(NSApp.sendAction(action, to: hide.target, from: hide))
    #expect(Settings.shared.overlayHidden)
    #expect(!window.isVisible)
    #expect(hide.state == .on)
    #expect(delegate.applicationShouldHandleReopen(NSApp, hasVisibleWindows: false))
    #expect(!window.isVisible)
    #expect(NSApp.sendAction(action, to: hide.target, from: hide))
    #expect(!Settings.shared.overlayHidden)
    #expect(window.isVisible)
    #expect(hide.state == .off)

    let hideLogo = try #require(menu.items.first { $0.title == "Hide Spotify Logo" })
    let logoAction = try #require(hideLogo.action)
    #expect(hideLogo.state == .off)
    #expect(NSApp.sendAction(logoAction, to: hideLogo.target, from: hideLogo))
    #expect(Settings.shared.spotifyLogoHidden)
    #expect(defaults.bool(forKey: "spotifyLogoHidden"))
    #expect(hideLogo.state == .on)
    #expect(NSApp.sendAction(logoAction, to: hideLogo.target, from: hideLogo))
    #expect(!Settings.shared.spotifyLogoHidden)
    #expect(hideLogo.state == .off)

    let positionMenu = try #require(menu.items.first { $0.title == "Position" }?.submenu)
    let topLeft = try #require(positionMenu.items.first { $0.title == "Top Left" })
    #expect(NSApp.sendAction(try #require(topLeft.action), to: topLeft.target, from: topLeft))
    #expect(Settings.shared.position == .topLeft)
    #expect(topLeft.state == .on)

    let sliders = menu.items.compactMap(\.view).compactMap { $0.subviews.compactMap { $0 as? NSSlider }.first }
    #expect(sliders.count == 3)
    for (slider, value) in zip(sliders, [60.0, 0.0, 18.0]) {
        slider.doubleValue = value
        #expect(NSApp.sendAction(try #require(slider.action), to: slider.target, from: slider))
    }
    #expect(Settings.shared.transparency == 60)
    #expect(Settings.shared.borderThickness == 0)
    #expect(Settings.shared.fontSize == 18)
}

@Test @MainActor func automaticallyHidesOverlayWhenPlaybackStops() throws {
    _ = NSApplication.shared
    let defaults = UserDefaults.standard
    let keys = ["overlayHidden", "hideWhenNotPlaying"]
    let originals = keys.map { defaults.object(forKey: $0) }
    defer {
        for (key, original) in zip(keys, originals) {
            if let original { defaults.set(original, forKey: key) }
            else { defaults.removeObject(forKey: key) }
        }
    }

    Settings.shared.overlayHidden = false
    defaults.removeObject(forKey: "hideWhenNotPlaying")
    #expect(!Settings.shared.hideWhenNotPlaying)
    let delegate = AppDelegate()
    let window = OverlayWindow(initialPosition: .bottomRight)
    window.isReleasedWhenClosed = false
    defer { window.orderOut(nil) }
    delegate.overlayWindow = window
    let menu = delegate.makeStatusMenu()
    let automatic = try #require(menu.items.first { $0.title == "Hide When Nothing Is Playing" })
    let action = try #require(automatic.action)
    let playing = try playback(playing: true, progress: 0, duration: 10000)
    let paused = try playback(playing: false, progress: 0, duration: 10000)
    let missingItem = try JSONDecoder().decode(SpotifyPlayback.self, from: Data(#"{"item":null,"progress_ms":null,"is_playing":true}"#.utf8))

    delegate.applyOverlayVisibility(playback: nil)
    #expect(window.isVisible)
    #expect(NSApp.sendAction(action, to: automatic.target, from: automatic))
    #expect(Settings.shared.hideWhenNotPlaying)
    #expect(defaults.bool(forKey: "hideWhenNotPlaying"))
    #expect(automatic.state == .on)
    #expect(!window.isVisible)

    delegate.applyOverlayVisibility(playback: playing)
    #expect(window.isVisible)
    delegate.applyOverlayVisibility(playback: paused)
    #expect(!window.isVisible)
    delegate.applyOverlayVisibility(playback: playing)
    #expect(window.isVisible)
    delegate.applyOverlayVisibility(playback: missingItem)
    #expect(!window.isVisible)
    delegate.applyOverlayVisibility(playback: nil)
    #expect(!window.isVisible)

    Settings.shared.overlayHidden = true
    delegate.applyOverlayVisibility(playback: playing)
    #expect(!window.isVisible)
    #expect(NSApp.sendAction(action, to: automatic.target, from: automatic))
    #expect(!Settings.shared.hideWhenNotPlaying)
    #expect(automatic.state == .off)
    #expect(!window.isVisible)
    Settings.shared.overlayHidden = false
    delegate.applyOverlayVisibility(playback: paused)
    #expect(window.isVisible)
}

@MainActor private final class PasteSpy: NSTextView {
    var didPaste = false
    override func paste(_ sender: Any?) { didPaste = true }
}

@MainActor private final class PasteEditorDelegate: NSObject, NSWindowDelegate {
    let editor = PasteSpy()

    override init() {
        super.init()
        editor.isFieldEditor = true
    }

    func windowWillReturnFieldEditor(_ sender: NSWindow, to client: Any?) -> Any? {
        editor
    }
}

@Test @MainActor func commandVPastesIntoClientIDField() throws {
    _ = NSApplication.shared
    let originalMenu = NSApp.mainMenu
    defer { NSApp.mainMenu = originalMenu }
    AppDelegate().installEditingMenu()
    let window = ClientIDWindow(clientID: "") { _ in }
    let editorDelegate = PasteEditorDelegate()
    window.delegate = editorDelegate
    defer { window.orderOut(nil) }
    let field = try #require(window.contentView?.subviews.compactMap { $0 as? NSTextField }.first { $0.isEditable })
    #expect(window.makeFirstResponder(field))
    #expect(window.firstResponder === editorDelegate.editor)
    let mainMenu = try #require(NSApp.mainMenu)
    let editMenu = try #require(mainMenu.items.compactMap(\.submenu).first { $0.title == "Edit" })
    let pasteItem = try #require(editMenu.items.first { $0.title == "Paste" })
    #expect(pasteItem.target == nil)
    #expect(pasteItem.action == #selector(NSText.paste(_:)))
    editMenu.autoenablesItems = false
    pasteItem.target = window.firstResponder
    let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
                                              timestamp: 0, windowNumber: window.windowNumber,
                                              context: nil, characters: "v", charactersIgnoringModifiers: "v",
                                              isARepeat: false, keyCode: 9))
    #expect(editMenu.performKeyEquivalent(with: event))
    #expect(editorDelegate.editor.didPaste)
}

@Test @MainActor func clientIDDialogAppliesTrimmedNonemptyValue() throws {
    _ = NSApplication.shared
    var applied: String?
    let window = ClientIDWindow(clientID: "") { applied = $0 }
    let content = try #require(window.contentView)
    content.layoutSubtreeIfNeeded()
    for subview in content.subviews {
        #expect(content.bounds.contains(subview.frame))
    }
    let field = try #require(content.subviews.compactMap { $0 as? NSTextField }.first { $0.isEditable })
    let apply = try #require(content.subviews.compactMap { $0 as? NSButton }.first)
    #expect(!apply.isEnabled)
    field.stringValue = "  example-client-id  "
    window.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
    #expect(apply.isEnabled)
    apply.performClick(nil)
    #expect(applied == "example-client-id")
}
