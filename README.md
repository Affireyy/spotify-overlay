# Spotify Overlay

A compact, always-on-top macOS Spotify widget inspired by SpotiCraft. It shows
the current track, album artwork, artist and playback progress, with seven
positions and appearance settings. Clicks pass through the widget; use
**Open Track in Spotify** in the menu to open the current track. Click the
menu-bar icon for settings, or use **Hide Overlay** to hide or show the widget
without disconnecting Spotify.

Enable **Hide When Nothing Is Playing** to hide the widget when playback is
paused, unavailable, or disconnected. It reappears when Spotify reports a track
playing, unless **Hide Overlay** is also enabled. Playback is polled every five
seconds; errors are shown in the menu.

The menu's **Hide Spotify Logo** option hides the attribution icon in the
overlay. Spotify's [branding guidelines](https://developer.spotify.com/documentation/design)
require attribution when displaying Spotify content.

## Install

Download the Apple Silicon DMG from
[GitHub Releases](https://github.com/Affireyy/spotify-overlay/releases/latest),
open it and drag Spotify Overlay into Applications. This build is ad-hoc signed
but **not notarized**; macOS may block its first launch. Use Finder's Open
command or System Settings > Privacy & Security to allow it. Run the copy in
Applications, not the copy in the disk image, so it can update itself.

## Connect Spotify

1. Create an app at the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard).
2. In its settings add the exact Redirect URI
   `http://127.0.0.1:43821/callback` and enable the Web API.
3. Open the menu and choose **Set Spotify Client ID...**, paste the Client ID,
   and click **Apply**. Approve access in the browser.
4. Start playing a track on Spotify. The widget polls your account periodically.

No client secret is needed. The refresh token is stored in macOS Keychain;
**Disconnect** removes it. Development-mode apps require the app owner to have
Spotify Premium, and Spotify restricts which users can access the app; add
other users in the dashboard if needed. See
[Spotify's development-mode guide](https://developer.spotify.com/documentation/web-api/tutorials/february-2026-migration-guide).

## Updates and building

Sparkle checks the GitHub Releases appcast automatically, verifies update
archives using an Ed25519 signature and installs updates automatically.
The menu also has a manual update check. Installations require a writable app in
Applications. The feed can only provide updates after a new signed release is
published.

Build with Swift 6.4 and macOS 12 or later:

```sh
swift test
bash Packaging/build-dmg.sh 1.0.1
```

With some Command Line Tools installations, `swift test` cannot locate its
Testing macro plugin. If so, run:

```sh
swift test -Xswiftc -load-plugin-library -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib
```

The DMG is in `build/`. Builds use the current machine's architecture; the
release script currently advertises Apple Silicon only. To publish from this
machine, after committing and pushing the version's source, run:

```sh
bash Packaging/publish-release.sh 1.0.1
```

The release signing key is stored under the Keychain account
`com.affireyy.spotify-overlay`. Back it up securely using Sparkle's documented
key-export procedure; never commit or share the private key. Losing it prevents
existing installations from accepting future updates. The app is not notarized
and may require manual approval on each machine.

Spotify's logo is an official Spotify brand asset, used for attribution; Spotify
and its logo are trademarks of Spotify AB. Track metadata and artwork are
provided by Spotify and remain subject to Spotify's terms.
