// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright © 2026 Jia Liu

import AppKit

/// Time picker with two wheels (minutes + seconds)
class TimePickerViewController: NSViewController, TitledPicker {
    var pickerTitle: String { return titleText }
    private let titleText: String
    private let completion: (Int) -> Void
    private let maxMinutes: Int

    private var selectedMinutes: Int = 0
    private var selectedSeconds: Int = 0

    private var eventMonitor: Any?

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
        view = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 400))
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

        let minScrollView = NSScrollView()
        minScrollView.hasVerticalScroller = true
        minScrollView.borderType = .bezelBorder
        minScrollView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(minScrollView)

        let minTableView = NSTableView()
        minTableView.dataSource = self
        minTableView.delegate = self
        minTableView.tag = 1
        minTableView.allowsMultipleSelection = false
        minTableView.allowsEmptySelection = false

        let minColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("minutes"))
        minColumn.width = 60
        minTableView.addTableColumn(minColumn)

        minScrollView.documentView = minTableView

        // Seconds column
        let secLabel = NSTextField(labelWithString: L("sec"))
        secLabel.font = .systemFont(ofSize: 12)
        secLabel.alignment = .center
        secLabel.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(secLabel)

        let secScrollView = NSScrollView()
        secScrollView.hasVerticalScroller = true
        secScrollView.borderType = .bezelBorder
        secScrollView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(secScrollView)

        let secTableView = NSTableView()
        secTableView.dataSource = self
        secTableView.delegate = self
        secTableView.tag = 2
        secTableView.allowsMultipleSelection = false
        secTableView.allowsEmptySelection = false

        let secColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("seconds"))
        secColumn.width = 60
        secTableView.addTableColumn(secColumn)

        secScrollView.documentView = secTableView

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

            container.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 12),
            container.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            container.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            container.bottomAnchor.constraint(equalTo: buttonStack.topAnchor, constant: -12),

            // Minutes column
            minLabel.topAnchor.constraint(equalTo: container.topAnchor),
            minLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            minLabel.widthAnchor.constraint(equalToConstant: 80),

            minScrollView.topAnchor.constraint(equalTo: minLabel.bottomAnchor, constant: 4),
            minScrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            minScrollView.widthAnchor.constraint(equalToConstant: 80),
            minScrollView.heightAnchor.constraint(equalToConstant: 280),
            minScrollView.bottomAnchor.constraint(equalTo: container.bottomAnchor),

            // Seconds column
            secLabel.topAnchor.constraint(equalTo: container.topAnchor),
            secLabel.leadingAnchor.constraint(equalTo: minScrollView.trailingAnchor, constant: 16),
            secLabel.widthAnchor.constraint(equalToConstant: 80),

            secScrollView.topAnchor.constraint(equalTo: secLabel.bottomAnchor, constant: 4),
            secScrollView.leadingAnchor.constraint(equalTo: minScrollView.trailingAnchor, constant: 16),
            secScrollView.widthAnchor.constraint(equalToConstant: 80),
            secScrollView.heightAnchor.constraint(equalToConstant: 280),
            secScrollView.bottomAnchor.constraint(equalTo: container.bottomAnchor),

            buttonStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -16),
            buttonStack.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            cancelButton.widthAnchor.constraint(equalToConstant: 80),
            doneButton.widthAnchor.constraint(equalToConstant: 80)
        ])

        // Set initial selection and scroll AFTER layout
        DispatchQueue.main.async {
            let rowHeight: CGFloat = 24

            minTableView.selectRowIndexes(IndexSet(integer: self.selectedMinutes), byExtendingSelection: false)
            secTableView.selectRowIndexes(IndexSet(integer: self.selectedSeconds), byExtendingSelection: false)

            let minScrollY = CGFloat(max(0, self.selectedMinutes - 2)) * rowHeight
            let secScrollY = CGFloat(max(0, self.selectedSeconds - 2)) * rowHeight

            minScrollView.contentView.setBoundsOrigin(NSPoint(x: 0, y: minScrollY))
            secScrollView.contentView.setBoundsOrigin(NSPoint(x: 0, y: secScrollY))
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

    override func viewWillAppear() {
        super.viewWillAppear()
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Esc
                self?.cancelTapped()
                return nil
            }
            return event
        }
    }

    override func viewWillDisappear() {
        super.viewWillDisappear()
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
}

extension TimePickerViewController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        return tableView.tag == 1 ? (maxMinutes + 1) : 60
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        return 24
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let cell = NSTextField(frame: NSRect(x: 0, y: 0, width: 60, height: 24))
        cell.isEditable = false
        cell.isBordered = false
        cell.drawsBackground = false
        cell.alignment = .center
        cell.font = .systemFont(ofSize: 14)

        if tableView.tag == 1 {
            cell.stringValue = "\(row)"
        } else {
            cell.stringValue = String(format: "%02d", row)
        }

        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard let tableView = notification.object as? NSTableView else { return }

        if tableView.tag == 1 {
            selectedMinutes = tableView.selectedRow
        } else if tableView.tag == 2 {
            selectedSeconds = tableView.selectedRow
        }
    }
}
