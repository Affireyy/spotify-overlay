import Foundation
import AppKit

class Settings: @unchecked Sendable {
    static let shared = Settings()
    
    private let defaults = UserDefaults.standard

    var overlayHidden: Bool {
        get { defaults.bool(forKey: "overlayHidden") }
        set {
            defaults.set(newValue, forKey: "overlayHidden")
            NotificationCenter.default.post(name: NSNotification.Name("OverlayVisibilityChanged"), object: nil)
        }
    }

    var hideWhenNotPlaying: Bool {
        get { defaults.bool(forKey: "hideWhenNotPlaying") }
        set {
            defaults.set(newValue, forKey: "hideWhenNotPlaying")
            NotificationCenter.default.post(name: NSNotification.Name("OverlayVisibilityChanged"), object: nil)
        }
    }

    var spotifyLogoHidden: Bool {
        get { defaults.bool(forKey: "spotifyLogoHidden") }
        set {
            defaults.set(newValue, forKey: "spotifyLogoHidden")
            NotificationCenter.default.post(name: NSNotification.Name("SettingsChanged"), object: nil)
        }
    }
    
    var position: WindowPosition {
        get {
            let stored = defaults.string(forKey: "windowPosition") ?? "bottomRight"
            return WindowPosition(rawValue: stored) ?? .bottomRight
        }
        set {
            defaults.set(newValue.rawValue, forKey: "windowPosition")
            NotificationCenter.default.post(name: NSNotification.Name("PositionChanged"), object: newValue)
        }
    }
    
    var backgroundColor: NSColor {
        get {
            let colorData = defaults.data(forKey: "backgroundColor")
            return colorData.flatMap { try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: $0) } ?? NSColor(hex: 0x14191D)
        }
        set {
            if let colorData = try? NSKeyedArchiver.archivedData(withRootObject: newValue, requiringSecureCoding: true) {
                defaults.set(colorData, forKey: "backgroundColor")
            }
            NotificationCenter.default.post(name: NSNotification.Name("SettingsChanged"), object: nil)
        }
    }
    
    var textColor: NSColor {
        get {
            let colorData = defaults.data(forKey: "textColor")
            return colorData.flatMap { try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: $0) } ?? NSColor(hex: 0xF4F7F5)
        }
        set {
            if let colorData = try? NSKeyedArchiver.archivedData(withRootObject: newValue, requiringSecureCoding: true) {
                defaults.set(colorData, forKey: "textColor")
            }
            NotificationCenter.default.post(name: NSNotification.Name("SettingsChanged"), object: nil)
        }
    }
    
    var borderColor: NSColor {
        get {
            let colorData = defaults.data(forKey: "borderColor")
            return colorData.flatMap { try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: $0) } ?? NSColor(hex: 0x1ED760)
        }
        set {
            if let colorData = try? NSKeyedArchiver.archivedData(withRootObject: newValue, requiringSecureCoding: true) {
                defaults.set(colorData, forKey: "borderColor")
            }
            NotificationCenter.default.post(name: NSNotification.Name("SettingsChanged"), object: nil)
        }
    }
    
    var transparency: Int {
        get {
            let stored = defaults.integer(forKey: "transparency")
            return stored > 0 ? stored : 85
        }
        set {
            defaults.set(newValue, forKey: "transparency")
            NotificationCenter.default.post(name: NSNotification.Name("SettingsChanged"), object: nil)
        }
    }
    
    var borderThickness: Int {
        get {
            defaults.object(forKey: "borderThickness") == nil ? 2 : defaults.integer(forKey: "borderThickness")
        }
        set {
            defaults.set(newValue, forKey: "borderThickness")
            NotificationCenter.default.post(name: NSNotification.Name("SettingsChanged"), object: nil)
        }
    }
    
    var fontSize: Int {
        get {
            let stored = defaults.integer(forKey: "fontSize")
            return stored > 0 ? stored : 13
        }
        set {
            defaults.set(newValue, forKey: "fontSize")
            NotificationCenter.default.post(name: NSNotification.Name("SettingsChanged"), object: nil)
        }
    }
}

enum WindowPosition: String, CaseIterable {
    case bottomLeft = "bottomLeft"
    case middleLeft = "middleLeft"
    case topLeft = "topLeft"
    case topMiddle = "topMiddle"
    case topRight = "topRight"
    case middleRight = "middleRight"
    case bottomRight = "bottomRight"
    
    var displayName: String {
        switch self {
        case .bottomLeft: return "Bottom Left"
        case .middleLeft: return "Middle Left"
        case .topLeft: return "Top Left"
        case .topMiddle: return "Top Middle"
        case .topRight: return "Top Right"
        case .middleRight: return "Middle Right"
        case .bottomRight: return "Bottom Right"
        }
    }
}

extension NSColor {
    convenience init(hex: Int, alpha: CGFloat = 1.0) {
        let red = CGFloat((hex >> 16) & 0xFF) / 255.0
        let green = CGFloat((hex >> 8) & 0xFF) / 255.0
        let blue = CGFloat(hex & 0xFF) / 255.0
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }
    
    var hexString: String {
        guard let components = self.cgColor.components, components.count >= 3 else {
            return "000000"
        }
        let red = Int(components[0] * 255)
        let green = Int(components[1] * 255)
        let blue = Int(components[2] * 255)
        return String(format: "%02X%02X%02X", red, green, blue)
    }
}
