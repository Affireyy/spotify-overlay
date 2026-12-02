#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

version="${1:-1.0.0}"
if [[ ! "$version" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]]; then
    echo "Usage: $0 [numeric-version, e.g. 1.0.0]" >&2
    exit 1
fi

swift build -c release
products="$(swift build -c release --show-bin-path)"
stage="build/package-$version"
app="$stage/Spotify Overlay.app"
dmg="build/SpotifyOverlay-$version.dmg"
if [[ -e "$stage" || -e "$dmg" ]]; then
    echo "Output already exists: $stage or $dmg; move it before rebuilding." >&2
    exit 1
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Frameworks" "$app/Contents/Resources"
cp Packaging/Info.plist "$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $version" "$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $version" "$app/Contents/Info.plist"
cp "$products/SpotifyOverlay" "$app/Contents/MacOS/SpotifyOverlay"
cp Packaging/OverlayIcon.icns "$app/Contents/Resources/OverlayIcon.icns"
ditto "$products/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
ditto "$products/SpotifyOverlay_SpotifyOverlay.bundle" "$app/Contents/Resources/SpotifyOverlay_SpotifyOverlay.bundle"
ln -s /Applications "$stage/Applications"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
hdiutil create -volname "Spotify Overlay" -srcfolder "$stage" -format UDZO "$dmg"
echo "Created $dmg (not notarized; Apple Silicon only on this machine)."
