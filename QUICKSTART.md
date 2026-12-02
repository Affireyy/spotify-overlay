# Quick Start Guide

> This older guide describes the original mockup and may be outdated. Use the
> [README](README.md) for installation and Spotify setup.

## Installation & Running

### Option 1: Run directly (Easiest)

```bash
./run.sh
```

### Option 2: Build and run manually

```bash
swift build --configuration release
.build/out/Products/Release/SpotifyOverlay
```

### Option 3: Run in development mode

```bash
swift run SpotifyOverlay
```

## First Launch

1. When you first launch the app, you'll see a small widget window appear in the **bottom right** of your screen
2. Click the **🎵** icon in the menu bar (top right of screen)
3. The Settings window will open
4. Configure your preferences:
   - Choose your preferred window position
   - Adjust colors to match your style
   - Set transparency to your liking
   - Customize border thickness and font size

## Controls

- **Menu Bar Icon** (🎵): Click to open/close settings
- **Window Dragging**: Click and drag the widget to reposition it (the position will be remembered)
- **Settings Changes**: All changes apply immediately to the overlay

## Customization

### Colors

The settings include three color pickers:

- **Background Color**: The main panel color (default: dark slate `#14191D`)
- **Text Color**: Song title and artist text (default: light off-white `#F4F7F5`)
- **Border Color**: Progress bar and border (default: Spotify green `#1ED760`)

Each shows the hex code and you can click to open the color picker.

### Transparency

Adjust from 10% (almost invisible) to 100% (fully opaque). Default is 85%.

### Border Thickness

Set from 0px (no border) to 8px. Default is 2px.

### Font Size

Adjust from 8pt to 20pt. Default is 13pt.

## Settings Storage

All settings are automatically saved to macOS UserDefaults and will persist after app restart.

Settings location:
```
~/Library/Preferences/com.apple.SpotifyOverlay.plist
```

(Note: This path may vary depending on how the app is registered)

## Troubleshooting

### App doesn't appear
- Check if the window is positioned off-screen
- Try resetting position to "Bottom Right" in settings
- Try moving it with mouse if visible

### Settings window won't open
- Try clicking the menu bar icon again
- Restart the app

### Window not staying on top
- This is a macOS feature - other fullscreen apps may overlap the widget
- The overlay should return to top when you switch away from fullscreen apps

## Tips & Tricks

- **Minimal footprint**: Set transparency to around 60-70% for a subtle look
- **Dark theme**: The default colors work great on light macOS backgrounds
- **Light theme**: Try inverting colors (light background, dark text) for light mode
- **Hide border**: Set border thickness to 0 for a seamless look

## Next Steps

The app is currently a UI skeleton ready for Spotify API integration. Future versions will:
- Display actual currently playing track
- Show real album artwork
- Include playback controls
- Add global keyboard shortcuts
