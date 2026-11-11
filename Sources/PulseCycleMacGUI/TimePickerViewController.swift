// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright © 2026 Jia Liu

import AppKit

/// Time picker with two dropdown menus (minutes + seconds)
class TimePickerViewController: NSViewController, TitledPicker {
    var pickerTitle: String { return titleText }
    private let titleText: String
    private let completion: (Int) -> Void
    private let maxMinutes: Int

    private var selectedMinutes: Int = 0
    private var selectedSeconds: Int = 0

    private var minPopUp: NSPopUpButton?
    private var secPopUp: NSPopUpButton?

    init(title: String, currentValue: Int, maxMinutes: Int, completion: @escaping (Int) -> Void) {
        self.titleText = title
        self.completion = completion
        self.maxMinutes = maxMinutes
        self.selectedMinutes = currentValue / 60
        self.selectedSeconds = currentValue % 60
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 160))
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    private func setupUI() {
        // Title
        let titleLabel = NSTextField(labelWithString: titleText)
        titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLabel.alignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleLabel)

        // Container for both columns
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(container)

        // Minutes column
        let minLabel = NSTextField(labelWithString: L("min"))
        minLabel.font = .systemFont(ofSize: 12)
        minLabel.alignment = .center
        minLabel.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(minLabel)

        let minPopUpButton = NSPopUpButton()
        minPopUpButton.translatesAutoresizingMaskIntoConstraints = false
        minPopUpButton.target = self
        minPopUpButton.action = #selector(minPopUpChanged)
        container.addSubview(minPopUpButton)
        minPopUp = minPopUpButton

        // Build minutes menu
        let minMenu = NSMenu()
        for i in 0...maxMinutes {
            let item = NSMenuItem(title: "\(i)", action: nil, keyEquivalent: "")
            item.tag = i
            minMenu.addItem(item)
        }
        minPopUpButton.menu = minMenu
        minPopUpButton.selectItem(at: selectedMinutes)

        // Seconds column
        let secLabel = NSTextField(labelWithString: L("sec"))
        secLabel.font = .systemFont(ofSize: 12)
        secLabel.alignment = .center
        secLabel.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(secLabel)

        let secPopUpButton = NSPopUpButton()
        secPopUpButton.translatesAutoresizingMaskIntoConstraints = false
        secPopUpButton.target = self
        secPopUpButton.action = #selector(secPopUpChanged)
        container.addSubview(secPopUpButton)
        secPopUp = secPopUpButton

        // Build seconds menu
        let secMenu = NSMenu()
        for i in 0...59 {
            let item = NSMenuItem(title: String(format: "%02d", i), action: nil, keyEquivalent: "")
            item.tag = i
            secMenu.addItem(item)
        }
        secPopUpButton.menu = secMenu
        secPopUpButton.selectItem(at: selectedSeconds)

        // Buttons
        let cancelButton = NSButton(title: L("Cancel"), target: self, action: #selector(cancelTapped))
        cancelButton.bezelStyle = .rounded
        cancelButton.translatesAutoresizingMaskIntoConstraints = false

        let doneButton = NSButton(title: L("Done"), target: self, action: #selector(doneTapped))
        doneButton.bezelStyle = .rounded
        doneButton.keyEquivalent = "\r"
        doneButton.translatesAutoresizingMaskIntoConstraints = false

        let buttonStack = NSStackView(views: [cancelButton, doneButton])
        buttonStack.orientation = .horizontal
        buttonStack.spacing = 16
        buttonStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(buttonStack)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.topAnchor, constant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            container.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 16),
            container.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            container.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            container.bottomAnchor.constraint(equalTo: buttonStack.topAnchor, constant: -16),

            // Minutes column
            minLabel.topAnchor.constraint(equalTo: container.topAnchor),
            minLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            minLabel.widthAnchor.constraint(equalToConstant: 100),

            minPopUpButton.topAnchor.constraint(equalTo: minLabel.bottomAnchor, constant: 4),
            minPopUpButton.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            minPopUpButton.widthAnchor.constraint(equalToConstant: 100),
            minPopUpButton.bottomAnchor.constraint(equalTo: container.bottomAnchor),

            // Seconds column
            secLabel.topAnchor.constraint(equalTo: container.topAnchor),
            secLabel.leadingAnchor.constraint(equalTo: minPopUpButton.trailingAnchor, constant: 16),
            secLabel.widthAnchor.constraint(equalToConstant: 100),

            secPopUpButton.topAnchor.constraint(equalTo: secLabel.bottomAnchor, constant: 4),
            secPopUpButton.leadingAnchor.constraint(equalTo: minPopUpButton.trailingAnchor, constant: 16),
            secPopUpButton.widthAnchor.constraint(equalToConstant: 100),
            secPopUpButton.bottomAnchor.constraint(equalTo: container.bottomAnchor),

            buttonStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -16),
            buttonStack.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            cancelButton.widthAnchor.constraint(equalToConstant: 80),
            doneButton.widthAnchor.constraint(equalToConstant: 80)
        ])
    }

    @objc private func minPopUpChanged() {
        if let index = minPopUp?.indexOfSelectedItem {
            selectedMinutes = index
        }
    }

    @objc private func secPopUpChanged() {
        if let index = secPopUp?.indexOfSelectedItem {
            selectedSeconds = index
        }
    }

    @objc private func cancelTapped() {
        view.window?.sheetParent?.endSheet(view.window!)
    }

    @objc private func doneTapped() {
        let totalSeconds = selectedMinutes * 60 + selectedSeconds
        completion(totalSeconds)
        view.window?.sheetParent?.endSheet(view.window!)
    }
}
