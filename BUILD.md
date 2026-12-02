# Build & Development Guide

> This older guide describes the original mockup and may be outdated. Use the
> [README](README.md) and `Packaging/` scripts for current build and release steps.

## Prerequisites

- macOS 12.0 or later
- Swift 6.4 or later (included with Xcode)
- Xcode Command Line Tools

## Building

### Quick Build

```bash
cd spotify-overlay
swift build
```

Output: `.build/out/Products/Debug/SpotifyOverlay`

### Release Build (Optimized)

```bash
swift build --configuration release
```

Output: `.build/out/Products/Release/SpotifyOverlay`

## Running

### Method 1: Using the run script

```bash
./run.sh
```

### Method 2: Swift run

```bash
swift run SpotifyOverlay
```

### Method 3: Direct execution

```bash
.build/out/Products/Debug/SpotifyOverlay
```

## Development Workflow

### File Organization

Each source file focuses on a single responsibility:

```
Sources/SpotifyOverlay/
├── main.swift           - App launch point
├── AppDelegate.swift    - Lifecycle, menu bar
├── OverlayWindow.swift  - Overlay window + rendering
├── SettingsWindow.swift - Settings UI
├── Settings.swift       - Data model + persistence
└── SpotifyOverlay.swift - Future features
```

### Making Changes

1. Edit files in `Sources/SpotifyOverlay/`
2. Run `swift build` to compile
3. Run `.build/out/Products/Debug/SpotifyOverlay` to test

Changes take effect immediately on rebuild.

### Key Files to Modify

#### For UI Changes
- **OverlayWindow.swift** (`drawSpotifyWidget` method in OverlayView class)
- Modify drawing code to change how the widget looks
- Add more text fields, images, shapes

#### For Layout Changes
- **OverlayWindow.swift** (`updatePosition` method in OverlayWindow class)
- Modify the x/y calculations to change positioning logic
- Change windowSize for different widget dimensions

#### For Settings Changes
- **SettingsWindow.swift** (`setupUI` method in SettingsViewController)
- Add new sliders, buttons, color pickers
- **Settings.swift** - Add corresponding property with UserDefaults persistence

#### For Data Model Changes
- **Settings.swift** (`Settings` class)
- Add new `var` property
- Implement getter/setter with UserDefaults storage

#### For Lifecycle Changes
- **AppDelegate.swift**
- Add initialization, cleanup, event handlers

## Common Tasks

### Add a New Setting

1. **Add property to Settings.swift**:
   ```swift
   var newSetting: Int {
       get {
           let stored = defaults.integer(forKey: "newSetting")
           return stored > 0 ? stored : 50  // default
       }
       set {
           defaults.set(newValue, forKey: "newSetting")
           NotificationCenter.default.post(name: NSNotification.Name("SettingsChanged"), object: nil)
       }
   }
   ```

2. **Add UI control to SettingsWindow.swift** in `setupUI`:
   ```swift
   let mySlider = NSSlider(frame: .zero)
   mySlider.minValue = 0
   mySlider.maxValue = 100
   mySlider.doubleValue = Double(Settings.shared.newSetting)
   mySlider.target = self
   mySlider.action = #selector(newSettingChanged(_:))
   contentView.addSubview(mySlider)
   
   // Add constraint...
   ```

3. **Add handler method**:
   ```swift
   @objc private func newSettingChanged(_ sender: NSSlider) {
       Settings.shared.newSetting = Int(sender.doubleValue)
   }
   ```

### Change Window Size

In OverlayWindow.swift, modify the `windowSize` property:

```swift
private let windowSize = NSSize(width: 400, height: 180)  // was 320x160
```

### Add a New Color Option

1. Add to Settings.swift (see "Add a New Setting" above)
2. Add color button in SettingsWindow.swift
3. Use in OverlayView.swift drawing code

### Change Default Colors

In Settings.swift, modify the hex values:

```swift
var backgroundColor: NSColor {
    get {
        // ... 
        return NSColor(hex: 0xFF0000)  // Red instead of dark slate
    }
    // ...
}
```

## Debugging

### Enable Detailed Output

Add print statements in drawing code:

```swift
print("Drawing widget at position: \(x), \(y)")
print("Window size: \(bounds.size)")
```

### Check Settings Storage

View saved settings via Terminal:

```bash
defaults read ~/Library/Preferences/ | grep -i spotify
```

Or use defaults command:

```bash
defaults read com.apple.SpotifyOverlay
```

### Monitor Notifications

Add logging in observers:

```swift
NotificationCenter.default.addObserver(
    self,
    selector: #selector(settingsChanged),
    name: NSNotification.Name("SettingsChanged"),
    object: nil
)

@objc private func settingsChanged() {
    print("Settings changed!")
    overlayView.needsDisplay = true
}
```

## Package Structure

```
Package.swift           - Swift package manifest
Sources/
  SpotifyOverlay/      - Main app source
Tests/
  SpotifyOverlayTests/ - Unit tests (empty)
.build/                - Build artifacts (auto-generated)
build/                 - Additional build outputs
.gitignore             - Git ignore rules
```

## Compilation Flags

The Package.swift currently uses:
- `-suppress-warnings` - Suppresses compiler warnings
- Can be removed to see all warnings

To enable stricter warnings for development:

```swift
// In Package.swift, replace swiftSettings:
swiftSettings: [
    .unsafeFlags(["-Xfrontend", "-warn-long-function-bodies=100"])
]
```

## Code Style

- **Swift 6** compatible
- Follows Swift naming conventions (camelCase for variables/functions)
- Comments only for non-obvious logic
- Use native AppKit types (NSView, NSWindow, etc.)
- Use NotificationCenter for loose coupling
- Prefer AutoLayout for UI positioning

## Testing

Currently tests are empty placeholders. To add tests:

```swift
// Tests/SpotifyOverlayTests/SpotifyOverlayTests.swift
import XCTest
@testable import SpotifyOverlay

final class SettingsTests: XCTestCase {
    func testDefaultPosition() {
        XCTAssertEqual(Settings.shared.position, .bottomRight)
    }
    
    func testSettingsPersistence() {
        Settings.shared.transparency = 50
        XCTAssertEqual(Settings.shared.transparency, 50)
    }
}
```

Run tests with:
```bash
swift test
```

## Optimization

For release builds, the app is stripped of debug symbols and optimized. Build time is typically:
- Debug: ~1 second (incremental)
- Release: ~3-5 seconds

Binary size:
- Debug: ~2-3 MB
- Release: ~1-1.5 MB (stripped)

## Troubleshooting

### "Build failed" on clean machine
- Install Xcode Command Line Tools: `xcode-select --install`
- Update Swift: `swift --version` should show 6.4+

### Window doesn't appear
- Check if running in background (use `ps aux | grep SpotifyOverlay`)
- Try restarting the app
- Check Console.app for crash logs

### Settings not saving
- Verify UserDefaults permission
- Check ~/Library/Preferences/ for plist file

### Compile errors
- Clear build: `rm -rf .build`
- Rebuild: `swift build`
- Check Swift version: `swift --version`

## Next Steps

1. **Integrate Spotify API** - Create SpotifyClient using Web API
2. **Add Real Data** - Replace mock data with API responses
3. **Add Animations** - Implement smooth transitions
4. **Add Controls** - Playback buttons in the widget
5. **Package as .app** - Create proper app bundle with icon
