#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:?Usage: publish-release.sh VERSION}"
if [[ ! "$version" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]]; then
    echo "Invalid version." >&2
    exit 1
fi
dmg="build/SpotifyOverlay-$version.dmg"
[[ -f "$dmg" ]] || { echo "Build $dmg first." >&2; exit 1; }
signer=".build/artifacts/sparkle/Sparkle/bin/sign_update"
signature="$("$signer" --account com.affireyy.spotify-overlay -p "$dmg")"
length="$(stat -f %z "$dmg")"
release_dir="build/release-$version"
if [[ -e "$release_dir" ]]; then
    echo "Output already exists: $release_dir" >&2
    exit 1
fi
mkdir -p "$release_dir"
feed="$release_dir/appcast.xml"
cat > "$feed" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
<channel>
  <title>Spotify Overlay Updates</title>
  <item>
    <title>Version $version</title>
    <sparkle:version>$version</sparkle:version>
    <sparkle:shortVersionString>$version</sparkle:shortVersionString>
    <sparkle:minimumSystemVersion>12.0.0</sparkle:minimumSystemVersion>
    <sparkle:hardwareRequirements>arm64</sparkle:hardwareRequirements>
    <enclosure url="https://github.com/Affireyy/spotify-overlay/releases/download/v$version/SpotifyOverlay-$version.dmg" sparkle:edSignature="$signature" length="$length" type="application/octet-stream" />
  </item>
</channel>
</rss>
EOF
gh release create "v$version" "$dmg" "$feed" --repo Affireyy/spotify-overlay --title "Spotify Overlay $version" --notes "Spotify Overlay $version for Apple Silicon macOS."
