import AppKit

class OverlayWindow: NSWindow {
    private var overlayView: OverlayView!
    private let windowSize = NSSize(width: 330, height: 110)
    private var progressTimer: Timer?

    init(initialPosition: WindowPosition) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: windowSize.width, height: windowSize.height),
                   styleMask: [.borderless],
                   backing: .buffered,
                   defer: false)

        overlayView = OverlayView()
        self.contentView = overlayView
        self.isOpaque = false
        self.backgroundColor = NSColor.clear
        self.level = .floating
        self.ignoresMouseEvents = false
        self.hasShadow = false

        updatePosition(initialPosition)
        observeNotifications()
        progressTimer = Timer.scheduledTimer(timeInterval: 1, target: self,
                                             selector: #selector(settingsChanged), userInfo: nil, repeats: true)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func observeNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(settingsChanged),
            name: NSNotification.Name("SettingsChanged"),
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(settingsChanged),
            name: SpotifyClient.changed,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(positionChanged),
            name: NSNotification.Name("PositionChanged"),
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    @objc private func settingsChanged() {
        overlayView.needsDisplay = true
    }

    @objc private func positionChanged() {
        updatePosition(Settings.shared.position)
    }

    @objc private func screenDidChange() {
        updatePosition(Settings.shared.position)
    }

    private func updatePosition(_ position: WindowPosition) {
        guard let screen = NSScreen.main else { return }
        
        let frame = screen.visibleFrame
        let margin: CGFloat = 10
        
        let x: CGFloat
        let y: CGFloat
        
        switch position {
        case .bottomLeft:
            x = frame.minX + margin
            y = frame.minY + margin
        case .middleLeft:
            x = frame.minX + margin
            y = frame.midY - windowSize.height / 2
        case .topLeft:
            x = frame.minX + margin
            y = frame.maxY - windowSize.height - margin
        case .topMiddle:
            x = frame.midX - windowSize.width / 2
            y = frame.maxY - windowSize.height - margin
        case .topRight:
            x = frame.maxX - windowSize.width - margin
            y = frame.maxY - windowSize.height - margin
        case .middleRight:
            x = frame.maxX - windowSize.width - margin
            y = frame.midY - windowSize.height / 2
        case .bottomRight:
            x = frame.maxX - windowSize.width - margin
            y = frame.minY + margin
        }
        
        self.setFrameOrigin(NSPoint(x: x, y: y))
    }

    override func mouseDown(with event: NSEvent) {
        if let url = SpotifyClient.shared.playback?.item?.external_urls.spotify {
            NSWorkspace.shared.open(url)
        }
    }
}

class OverlayView: NSView {
    private let spotifyMark = Bundle.module.url(forResource: "Spotify", withExtension: "png").flatMap(NSImage.init(contentsOf:))

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        
        let settings = Settings.shared
        
        // Draw background with transparency
        let bgColor = settings.backgroundColor.withAlphaComponent(CGFloat(settings.transparency) / 100.0)
        bgColor.setFill()
        NSBezierPath(rect: bounds).fill()
        
        // Draw border
        let borderThickness = CGFloat(settings.borderThickness)
        if borderThickness > 0 {
            let borderColor = settings.borderColor
            borderColor.setStroke()
            let path = NSBezierPath(rect: bounds.insetBy(dx: borderThickness / 2, dy: borderThickness / 2))
            path.lineWidth = borderThickness
            path.stroke()
        }
        
        drawSpotifyWidget()
    }
    
    private func drawSpotifyWidget() {
        let settings = Settings.shared
        let textColor = settings.textColor
        let client = SpotifyClient.shared
        let cover = NSRect(x: 12, y: 40, width: 56, height: 56)
        if let image = client.artwork {
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(roundedRect: cover, xRadius: 4, yRadius: 4).addClip()
            image.draw(in: cover)
            NSGraphicsContext.restoreGraphicsState()
        } else {
            textColor.withAlphaComponent(0.12).setFill()
            NSBezierPath(roundedRect: cover, xRadius: 4, yRadius: 4).fill()
        }

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: CGFloat(settings.fontSize), weight: .medium),
            .foregroundColor: textColor, .paragraphStyle: paragraph
        ]
        let artistAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: CGFloat(settings.fontSize)),
            .foregroundColor: textColor.withAlphaComponent(0.7), .paragraphStyle: paragraph
        ]
        let item = client.playback?.item
        ((item?.name ?? client.status) as NSString).draw(in: NSRect(x: 80, y: 75, width: 235, height: 23), withAttributes: titleAttributes)
        ((item?.artists.map(\.name).joined(separator: ", ") ?? "") as NSString).draw(in: NSRect(x: 80, y: 51, width: 235, height: 23), withAttributes: artistAttributes)
        if item != nil {
            spotifyMark?.draw(in: NSRect(x: 291, y: 39, width: 22, height: 22))
        }

        let bar = NSRect(x: 12, y: 25, width: bounds.width - 24, height: 4)
        textColor.withAlphaComponent(0.25).setFill()
        bar.fill()
        if let item, let playback = client.playback, item.duration_ms > 0 {
            let elapsedMilliseconds = playback.progress(at: Date(), sampledAt: client.sampledAt)
            let progress = CGFloat(elapsedMilliseconds) / CGFloat(item.duration_ms)
            settings.borderColor.setFill()
            NSRect(x: bar.minX, y: bar.minY, width: bar.width * progress, height: bar.height).fill()
            let timeAttributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 9), .foregroundColor: textColor.withAlphaComponent(0.7)
            ]
            let elapsed = formatTime(elapsedMilliseconds) as NSString
            let duration = formatTime(item.duration_ms) as NSString
            elapsed.draw(at: NSPoint(x: bar.minX, y: 8), withAttributes: timeAttributes)
            duration.draw(at: NSPoint(x: bar.maxX - duration.size(withAttributes: timeAttributes).width, y: 8), withAttributes: timeAttributes)
        }
    }

    private func formatTime(_ milliseconds: Int) -> String {
        let seconds = max(0, milliseconds / 1000)
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
