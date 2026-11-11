// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright © 2026 Jia Liu

import AppKit

/// Single column picker with dropdown menu
class PickerViewController: NSViewController, TitledPicker {
    var pickerTitle: String { return titleText }
    private let titleText: String
    private let completion: (Int) -> Void

    private var values: [Int] = []
    private var selectedIndex: Int = 0
    private var unit: String? = nil

    private var popUpButton: NSPopUpButton?

    init(title: String, values: [Int], currentValue: Int, unit: String? = nil, completion: @escaping (Int) -> Void) {
        self.titleText = title
        self.completion = completion
        self.values = values
        self.selectedIndex = values.firstIndex(of: currentValue) ?? 0
        self.unit = unit
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 160))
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

        // Container
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(container)

        // Unit label (if provided)
        if let unit = unit {
            let unitLabel = NSTextField(labelWithString: unit)
            unitLabel.font = .systemFont(ofSize: 12)
            unitLabel.alignment = .center
            unitLabel.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(unitLabel)

            let popUp = NSPopUpButton()
            popUp.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(popUp)
            popUpButton = popUp

            NSLayoutConstraint.activate([
                unitLabel.topAnchor.constraint(equalTo: container.topAnchor),
                unitLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                unitLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor),

                popUp.topAnchor.constraint(equalTo: unitLabel.bottomAnchor, constant: 4),
                popUp.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                popUp.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                popUp.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                popUp.widthAnchor.constraint(equalToConstant: 100)
            ])
        } else {
            let popUp = NSPopUpButton()
            popUp.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(popUp)
            popUpButton = popUp

            NSLayoutConstraint.activate([
                popUp.topAnchor.constraint(equalTo: container.topAnchor),
                popUp.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                popUp.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                popUp.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                popUp.widthAnchor.constraint(equalToConstant: 100)
            ])
        }

        // Build menu
        let menu = NSMenu()
        for (index, value) in values.enumerated() {
            let item = NSMenuItem(title: "\(value)", action: nil, keyEquivalent: "")
            item.tag = index
            menu.addItem(item)
        }
        popUpButton?.menu = menu
        popUpButton?.selectItem(at: selectedIndex)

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
            container.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            container.bottomAnchor.constraint(equalTo: buttonStack.topAnchor, constant: -16),

            buttonStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -16),
            buttonStack.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            cancelButton.widthAnchor.constraint(equalToConstant: 80),
            doneButton.widthAnchor.constraint(equalToConstant: 80)
        ])
    }

    @objc private func cancelTapped() {
        view.window?.sheetParent?.endSheet(view.window!)
    }

    @objc private func doneTapped() {
        if let index = popUpButton?.indexOfSelectedItem, index < values.count {
            completion(values[index])
        }
        view.window?.sheetParent?.endSheet(view.window!)
    }
}
