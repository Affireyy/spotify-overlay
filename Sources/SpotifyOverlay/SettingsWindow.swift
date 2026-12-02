import AppKit

private class FlippedDocumentView: NSView {
    override var isFlipped: Bool { true }
}

class SettingsWindow: NSWindow {
    private var settingsViewController: SettingsViewController!

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 400, height: 500),
                   styleMask: [.titled, .closable, .miniaturizable],
                   backing: .buffered,
                   defer: false)

        self.title = "Spotify Overlay Settings"
        settingsViewController = SettingsViewController()
        self.contentViewController = settingsViewController
        self.isReleasedWhenClosed = false
        self.center()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

class SettingsViewController: NSViewController {
    private let clientIDField = NSTextField()
    private let statusLabel = NSTextField(wrappingLabelWithString: "")

    override func loadView() {
        view = NSView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    private func setupUI() {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true

        let contentView = FlippedDocumentView()
        contentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = contentView

        view.addSubview(scrollView)
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor)
        ])

        let padding: CGFloat = 20

        let spotifyLabel = createLabel("Spotify Client ID:", bold: true)
        let connectButton = NSButton(title: "Connect Spotify", target: self, action: #selector(connectSpotify))
        let disconnectButton = NSButton(title: "Disconnect", target: self, action: #selector(disconnectSpotify))
        let updateButton = NSButton(title: "Check for Updates...", target: self, action: #selector(checkForUpdates))
        let quitButton = NSButton(title: "Quit", target: NSApp, action: #selector(NSApplication.terminate(_:)))
        clientIDField.placeholderString = "Spotify developer app Client ID"
        clientIDField.stringValue = SpotifyClient.shared.clientID
        statusLabel.stringValue = SpotifyClient.shared.status
        for control in [spotifyLabel, clientIDField, connectButton, disconnectButton, statusLabel, updateButton, quitButton] as [NSView] {
            control.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(control)
        }
        NSLayoutConstraint.activate([
            spotifyLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: padding),
            spotifyLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding),
            clientIDField.topAnchor.constraint(equalTo: spotifyLabel.bottomAnchor, constant: 8),
            clientIDField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding),
            clientIDField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -padding),
            connectButton.topAnchor.constraint(equalTo: clientIDField.bottomAnchor, constant: 8),
            connectButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding),
            disconnectButton.centerYAnchor.constraint(equalTo: connectButton.centerYAnchor),
            disconnectButton.leadingAnchor.constraint(equalTo: connectButton.trailingAnchor, constant: 8),
            statusLabel.topAnchor.constraint(equalTo: connectButton.bottomAnchor, constant: 8),
            statusLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding),
            statusLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -padding),
            updateButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 8),
            updateButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding),
            quitButton.centerYAnchor.constraint(equalTo: updateButton.centerYAnchor),
            quitButton.leadingAnchor.constraint(equalTo: updateButton.trailingAnchor, constant: 8)
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(spotifyChanged),
                                               name: SpotifyClient.changed, object: nil)

        // Position section
        let positionLabel = createLabel("Window Position:", bold: true)
        contentView.addSubview(positionLabel)
        positionLabel.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            positionLabel.topAnchor.constraint(equalTo: updateButton.bottomAnchor, constant: padding),
            positionLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding),
            positionLabel.widthAnchor.constraint(equalTo: contentView.widthAnchor, constant: -padding * 2)
        ])
        var previousView: NSView? = positionLabel

        for position in WindowPosition.allCases {
            let button = NSButton(frame: .zero)
            button.setButtonType(.radio)
            button.title = position.displayName
            button.target = self
            button.action = #selector(positionChanged(_:))
            button.tag = WindowPosition.allCases.firstIndex(of: position) ?? 0

            if Settings.shared.position == position {
                button.state = .on
            }

            contentView.addSubview(button)
            button.translatesAutoresizingMaskIntoConstraints = false

            NSLayoutConstraint.activate([
                button.topAnchor.constraint(equalTo: previousView!.bottomAnchor, constant: 8),
                button.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding + 20),
                button.widthAnchor.constraint(equalTo: contentView.widthAnchor, constant: -padding * 2 - 20)
            ])
            previousView = button
        }

        // Appearance section
        let appearanceLabel = createLabel("Appearance", bold: true)
        contentView.addSubview(appearanceLabel)
        appearanceLabel.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            appearanceLabel.topAnchor.constraint(equalTo: previousView!.bottomAnchor, constant: padding),
            appearanceLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding),
            appearanceLabel.widthAnchor.constraint(equalTo: contentView.widthAnchor, constant: -padding * 2)
        ])
        previousView = appearanceLabel

        // Transparency slider
        let transparencyLabel = createLabel("Transparency: \(Settings.shared.transparency)%")
        contentView.addSubview(transparencyLabel)
        transparencyLabel.translatesAutoresizingMaskIntoConstraints = false

        let transparencySlider = NSSlider(frame: .zero)
        transparencySlider.minValue = 10
        transparencySlider.maxValue = 100
        transparencySlider.doubleValue = Double(Settings.shared.transparency)
        transparencySlider.target = self
        transparencySlider.action = #selector(transparencyChanged(_:))
        contentView.addSubview(transparencySlider)
        transparencySlider.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            transparencyLabel.topAnchor.constraint(equalTo: previousView!.bottomAnchor, constant: 12),
            transparencyLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding),
            transparencySlider.topAnchor.constraint(equalTo: transparencyLabel.bottomAnchor, constant: 8),
            transparencySlider.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding),
            transparencySlider.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -padding)
        ])
        previousView = transparencySlider

        // Border thickness slider
        let borderThicknessLabel = createLabel("Border Thickness: \(Settings.shared.borderThickness)px")
        contentView.addSubview(borderThicknessLabel)
        borderThicknessLabel.translatesAutoresizingMaskIntoConstraints = false

        let borderThicknessSlider = NSSlider(frame: .zero)
        borderThicknessSlider.minValue = 0
        borderThicknessSlider.maxValue = 8
        borderThicknessSlider.doubleValue = Double(Settings.shared.borderThickness)
        borderThicknessSlider.target = self
        borderThicknessSlider.action = #selector(borderThicknessChanged(_:))
        contentView.addSubview(borderThicknessSlider)
        borderThicknessSlider.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            borderThicknessLabel.topAnchor.constraint(equalTo: previousView!.bottomAnchor, constant: 12),
            borderThicknessLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding),
            borderThicknessSlider.topAnchor.constraint(equalTo: borderThicknessLabel.bottomAnchor, constant: 8),
            borderThicknessSlider.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding),
            borderThicknessSlider.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -padding)
        ])
        previousView = borderThicknessSlider

        // Font size slider
        let fontSizeLabel = createLabel("Font Size: \(Settings.shared.fontSize)pt")
        contentView.addSubview(fontSizeLabel)
        fontSizeLabel.translatesAutoresizingMaskIntoConstraints = false

        let fontSizeSlider = NSSlider(frame: .zero)
        fontSizeSlider.minValue = 8
        fontSizeSlider.maxValue = 20
        fontSizeSlider.doubleValue = Double(Settings.shared.fontSize)
        fontSizeSlider.target = self
        fontSizeSlider.action = #selector(fontSizeChanged(_:))
        contentView.addSubview(fontSizeSlider)
        fontSizeSlider.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            fontSizeLabel.topAnchor.constraint(equalTo: previousView!.bottomAnchor, constant: 12),
            fontSizeLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding),
            fontSizeSlider.topAnchor.constraint(equalTo: fontSizeLabel.bottomAnchor, constant: 8),
            fontSizeSlider.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: padding),
            fontSizeSlider.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -padding),
            fontSizeSlider.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -padding)
        ])

        objc_setAssociatedObject(transparencySlider, "label", transparencyLabel, .OBJC_ASSOCIATION_RETAIN)
        objc_setAssociatedObject(borderThicknessSlider, "label", borderThicknessLabel, .OBJC_ASSOCIATION_RETAIN)
        objc_setAssociatedObject(fontSizeSlider, "label", fontSizeLabel, .OBJC_ASSOCIATION_RETAIN)
    }

    private func createLabel(_ text: String, bold: Bool = false) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        if bold {
            label.font = NSFont.boldSystemFont(ofSize: 13)
        }
        return label
    }

    @objc private func connectSpotify() {
        SpotifyClient.shared.connect(clientID: clientIDField.stringValue)
    }

    @objc private func disconnectSpotify() {
        SpotifyClient.shared.disconnect()
    }

    @objc private func spotifyChanged() {
        statusLabel.stringValue = SpotifyClient.shared.status
    }

    @objc private func checkForUpdates() {
        NotificationCenter.default.post(name: Notification.Name("CheckForUpdates"), object: nil)
    }

    @objc private func positionChanged(_ sender: NSButton) {
        let index = sender.tag
        if index < WindowPosition.allCases.count {
            Settings.shared.position = WindowPosition.allCases[index]
        }
    }

    @objc private func transparencyChanged(_ sender: NSSlider) {
        let value = Int(sender.doubleValue)
        Settings.shared.transparency = value
        if let label = objc_getAssociatedObject(sender, "label") as? NSTextField {
            label.stringValue = "Transparency: \(value)%"
        }
    }

    @objc private func borderThicknessChanged(_ sender: NSSlider) {
        let value = Int(sender.doubleValue)
        Settings.shared.borderThickness = value
        if let label = objc_getAssociatedObject(sender, "label") as? NSTextField {
            label.stringValue = "Border Thickness: \(value)px"
        }
    }

    @objc private func fontSizeChanged(_ sender: NSSlider) {
        let value = Int(sender.doubleValue)
        Settings.shared.fontSize = value
        if let label = objc_getAssociatedObject(sender, "label") as? NSTextField {
            label.stringValue = "Font Size: \(value)pt"
        }
    }
}
