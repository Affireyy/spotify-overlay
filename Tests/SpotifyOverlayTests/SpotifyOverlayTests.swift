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

@Test @MainActor func settingsDocumentCanScrollToSpotifyAndAppearance() throws {
    _ = NSApplication.shared
    let controller = SettingsViewController()
    controller.loadView()
    controller.viewDidLoad()
    controller.view.frame = NSRect(x: 0, y: 0, width: 400, height: 500)
    controller.view.layoutSubtreeIfNeeded()
    let scroll = try #require(controller.view.subviews.first as? NSScrollView)
    let document = try #require(scroll.documentView)
    document.layoutSubtreeIfNeeded()
    #expect(document.frame.height > scroll.contentView.bounds.height)
    #expect(document.subviews.contains { ($0 as? NSButton)?.title == "Connect Spotify" })
    #expect(document.subviews.contains { ($0 as? NSTextField)?.stringValue.hasPrefix("Font Size:") == true })
}
