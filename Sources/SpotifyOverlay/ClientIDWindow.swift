import AppKit

final class ClientIDWindow: NSWindow, NSTextFieldDelegate {
    private let clientIDField = NSTextField()
    private let applyButton = NSButton(title: "Apply", target: nil, action: nil)
    private let onApply: (String) -> Void

    init(clientID: String, onApply: @escaping (String) -> Void) {
        self.onApply = onApply
        super.init(contentRect: NSRect(x: 0, y: 0, width: 380, height: 125),
                   styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "Spotify Client ID"
        isReleasedWhenClosed = false

        let content = NSView()
        contentView = content
        let label = NSTextField(labelWithString: "Spotify Client ID:")
        clientIDField.placeholderString = "Paste your Spotify Client ID"
        clientIDField.stringValue = clientID
        clientIDField.delegate = self
        applyButton.target = self
        applyButton.action = #selector(apply)
        applyButton.keyEquivalent = "\r"
        for control in [label, clientIDField, applyButton] as [NSView] {
            control.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(control)
        }
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: content.topAnchor, constant: 18),
            label.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            clientIDField.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 8),
            clientIDField.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            clientIDField.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            applyButton.topAnchor.constraint(equalTo: clientIDField.bottomAnchor, constant: 12),
            applyButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20)
        ])
        updateApplyButton()
        center()
        initialFirstResponder = clientIDField
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func controlTextDidChange(_ notification: Notification) {
        updateApplyButton()
    }

    private func updateApplyButton() {
        applyButton.isEnabled = !clientIDField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @objc private func apply() {
        let clientID = clientIDField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clientID.isEmpty else { return }
        onApply(clientID)
        close()
    }
}
