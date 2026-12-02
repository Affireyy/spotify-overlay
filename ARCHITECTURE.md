# Architecture Overview

> This historical overview describes the original mockup; see the
> [README](README.md) and source code for the current implementation.

## Project Structure

```
Sources/SpotifyOverlay/
├── main.swift           - Application entry point (200 lines)
├── AppDelegate.swift    - Application lifecycle, menu bar setup (60 lines)
├── OverlayWindow.swift  - Overlay window + rendering logic (200 lines)
├── SettingsWindow.swift - Settings UI with sliders and color pickers (175 lines)
├── Settings.swift       - Settings model and persistence (125 lines)
└── SpotifyOverlay.swift - Placeholder for future features
```

**Total: ~642 lines of Swift code**

## Component Overview

### 1. **main.swift** - Entry Point
- Sets up NSApplication
- Instantiates AppDelegate
- Runs the main event loop

### 2. **AppDelegate.swift** - Lifecycle Manager
- Handles application startup and shutdown
- Creates and manages the menu bar status item
- Instantiates the overlay window and settings window
- Manages window lifecycle

### 3. **OverlayWindow.swift** - Overlay UI & Rendering
Two classes:

**OverlayWindow**:
- NSWindow subclass that creates a borderless, always-on-top window
- Handles window positioning (7 positions)
- Observes settings changes via NotificationCenter
- Implements mouse dragging for repositioning

**OverlayView**:
- NSView subclass that renders the widget
- Draws background with transparency
- Renders border with configurable thickness
- Displays mock Spotify widget with:
  - Album cover placeholder (music note icon)
  - Song title and artist name
  - Progress bar with time labels (elapsed/duration)
- Uses NSBezierPath for shapes and NSAttributedString for text

### 4. **SettingsWindow.swift** - Settings UI
Two classes:

**SettingsWindow**:
- NSWindow subclass for the settings dialog
- Contains the SettingsViewController

**SettingsViewController**:
- NSViewController that builds the entire settings UI using AutoLayout
- Creates scrollable container with:
  - 7 radio buttons for position selection
  - 3 color buttons (bg, text, border)
  - 3 sliders (transparency, border thickness, font size)
- Uses objc_setAssociatedObject to store closures and state
- Responds to slider changes and updates labels in real-time
- Posts NotificationCenter notifications when settings change

### 5. **Settings.swift** - Persistent Storage
Two components:

**Settings Class**:
- Singleton pattern for accessing user preferences
- Uses UserDefaults for persistence
- Properties for all configurable values:
  - `position` (WindowPosition enum)
  - `backgroundColor`, `textColor`, `borderColor` (NSColor)
  - `transparency` (Int: 10-100)
  - `borderThickness` (Int: 0-8)
  - `fontSize` (Int: 8-20)
- Posts NotificationCenter notifications when settings change

**WindowPosition Enum**:
- 7 position cases matching the 7 positions
- Includes displayName for UI labels
- Conforms to CaseIterable for easy enumeration

**NSColor Extensions**:
- `init(hex:alpha:)` - Create NSColor from hex values
- `hexString` property - Convert NSColor to hex string

## Data Flow

```
Settings.swift (UserDefaults)
        ↑
        ↓ (NotificationCenter)
AppDelegate
    ↓
OverlayWindow ← SettingsWindow
    ↓             ↓
OverlayView ← SettingsViewController
```

## Key Design Patterns

### 1. **Singleton Pattern**
- `Settings.shared` - Global access to settings

### 2. **Observer Pattern**
- NotificationCenter for settings changes:
  - `"PositionChanged"` - When position is updated
  - `"SettingsChanged"` - When colors/sizes change

### 3. **MVC (sort of)**
- Model: Settings.swift
- View: OverlayView, SettingsViewController
- Controller: AppDelegate, OverlayWindow

### 4. **Persistence**
- UserDefaults for all settings
- Automatically loads on app start
- Automatically saves on change

## Threading Model

- All UI operations on main thread (implicit with AppKit)
- Settings are accessed from main thread only
- NotificationCenter posts on posting thread (main)

## Future Integration Points

### For Spotify API Integration:

1. **Create SpotifyClient.swift**
   ```swift
   class SpotifyClient {
       func getCurrentTrack() -> Track?
       func getPlaybackState() -> PlaybackState?
       func play() -> Bool
       func pause() -> Bool
       func next() -> Bool
       func previous() -> Bool
   }
   ```

2. **Update OverlayView to use real data**
   - Replace hardcoded "Now Playing" with actual track name
   - Replace placeholder album cover with real artwork
   - Replace mock progress with real playback progress
   - Add animation when track changes

3. **Add Timer in AppDelegate**
   - Poll Spotify API every 500ms for playback updates
   - Update overlay when track changes

4. **Add Playback Controls**
   - Buttons in the overlay for play/pause/next/previous
   - Keyboard shortcuts via NSEvent

## Color Scheme

Default color palette (from SpotiCraft):
- Background: `#14191D` (RGB: 20, 25, 29) - Dark slate
- Text: `#F4F7F5` (RGB: 244, 247, 245) - Off-white
- Border/Progress: `#1ED760` (RGB: 30, 215, 96) - Spotify Green

## Window Specifications

- **Size**: 320 x 160 pixels (can be resized in OverlayWindow.swift)
- **Style**: Borderless (no title bar or close button)
- **Level**: `.floating` (always on top)
- **Transparency**: Configurable (10-100%, default 85%)
- **Interactions**: Can be dragged by clicking

## Performance Considerations

- Uses NSView for rendering (efficient for static content)
- Only redraws when settings change (via `needsDisplay = true`)
- Lightweight notification-based updates
- No continuous animation loops (ready for addition)

## Extensibility

The architecture is designed to be easily extended:

1. **Add Spotify API** - Create SpotifyClient, update OverlayView
2. **Add Keyboard Shortcuts** - Register with NSEvent in AppDelegate
3. **Add Window Animations** - Use NSViewAnimationContext in OverlayView
4. **Add Themes** - Add preset themes to Settings
5. **Add Multi-Monitor Support** - Extend positioning logic
6. **Add Hotkeys** - Use SwiftHotKey or similar library

All additions can integrate cleanly through the existing Settings and NotificationCenter infrastructure.
