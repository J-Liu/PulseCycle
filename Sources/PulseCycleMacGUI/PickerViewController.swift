// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright © 2026 Jia Liu

import AppKit

/// Picker window for selecting values (single or dual column)
class PickerViewController: NSViewController {
    private let titleText: String
    private let completion: (Int) -> Void

    // Single column
    private var singleValues: [Int] = []
    private var initialSingleIndex: Int = 0
    private var isSingleColumn: Bool = false
    private var singleColumnUnit: String? = nil

    // Dual column (minutes + seconds)
    private var minutes: [Int] = []
    private var seconds: [Int] = []
    private var selectedMinutes: Int = 0
    private var selectedSeconds: Int = 0

    private var singleTableView: NSTableView?
    private var singleScrollView: NSScrollView?
    private var minutesTableView: NSTableView?
    private var minutesScrollView: NSScrollView?
    private var secondsTableView: NSTableView?
    private var secondsScrollView: NSScrollView?
    private var contentView: NSView?

    private var eventMonitor: Any?

    // Single column initializer
    init(title: String, values: [Int], currentValue: Int, unit: String? = nil, completion: @escaping (Int) -> Void) {
        self.titleText = title
        self.completion = completion
        self.singleValues = values
        self.initialSingleIndex = values.firstIndex(of: currentValue) ?? 0
        self.isSingleColumn = true
        self.singleColumnUnit = unit
        super.init(nibName: nil, bundle: nil)
    }

    // Dual column initializer
    init(title: String, currentValue: Int, maxMinutes: Int, completion: @escaping (Int) -> Void) {
        self.titleText = title
        self.completion = completion
        self.isSingleColumn = false

        minutes = Array(0...maxMinutes)
        seconds = Array(0...59)
        selectedMinutes = currentValue / 60
        selectedSeconds = currentValue % 60

        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let width: CGFloat = isSingleColumn ? 200 : 320
        view = NSView(frame: NSRect(x: 0, y: 0, width: width, height: 400))
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    func scrollToInitial() {
        view.layoutSubtreeIfNeeded()

        let rowHeight: CGFloat = 24

        if isSingleColumn {
            if let tableView = singleTableView, let scrollView = singleScrollView {
                tableView.selectRowIndexes(IndexSet(integer: initialSingleIndex), byExtendingSelection: false)
                let scrollRow = max(0, initialSingleIndex - 2)
                let y = CGFloat(scrollRow) * rowHeight
                scrollView.contentView.setBoundsOrigin(NSPoint(x: 0, y: y))
            }
        } else {
            if let tableView = minutesTableView, let scrollView = minutesScrollView {
                tableView.selectRowIndexes(IndexSet(integer: selectedMinutes), byExtendingSelection: false)
                let scrollRow = max(0, selectedMinutes - 2)
                let y = CGFloat(scrollRow) * rowHeight
                scrollView.contentView.setBoundsOrigin(NSPoint(x: 0, y: y))
            }
            if let tableView = secondsTableView, let scrollView = secondsScrollView {
                tableView.selectRowIndexes(IndexSet(integer: selectedSeconds), byExtendingSelection: false)
                let scrollRow = max(0, selectedSeconds - 2)
                let y = CGFloat(scrollRow) * rowHeight
                scrollView.contentView.setBoundsOrigin(NSPoint(x: 0, y: y))
            }
        }
    }

    private func setupUI() {
        // Title
        let titleLabel = NSTextField(labelWithString: titleText)
        titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLabel.alignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleLabel)

        if isSingleColumn {
            setupSingleColumn()
        } else {
            setupDualColumn()
        }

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

            contentView!.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 12),
            contentView!.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            contentView!.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16),
            contentView!.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            contentView!.bottomAnchor.constraint(equalTo: buttonStack.topAnchor, constant: -12),

            buttonStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -16),
            buttonStack.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            cancelButton.widthAnchor.constraint(equalToConstant: 80),
            doneButton.widthAnchor.constraint(equalToConstant: 80)
        ])
    }

    private func setupSingleColumn() {
        if let unit = singleColumnUnit {
            // With unit label
            let container = NSView()
            container.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(container)
            contentView = container

            let unitLabel = NSTextField(labelWithString: unit)
            unitLabel.font = .systemFont(ofSize: 12)
            unitLabel.alignment = .center
            unitLabel.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(unitLabel)

            let scrollView = NSScrollView()
            scrollView.hasVerticalScroller = true
            scrollView.borderType = .bezelBorder
            scrollView.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(scrollView)

            let tableView = NSTableView()
            tableView.dataSource = self
            tableView.delegate = self
            tableView.allowsMultipleSelection = false
            tableView.allowsEmptySelection = false
            tableView.selectionHighlightStyle = .regular

            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("value"))
            column.width = 160
            tableView.addTableColumn(column)

            scrollView.documentView = tableView
            singleTableView = tableView
            singleScrollView = scrollView

            NSLayoutConstraint.activate([
                unitLabel.topAnchor.constraint(equalTo: container.topAnchor),
                unitLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                unitLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor),

                scrollView.topAnchor.constraint(equalTo: unitLabel.bottomAnchor, constant: 4),
                scrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                scrollView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                scrollView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                scrollView.widthAnchor.constraint(equalToConstant: 80),
                scrollView.heightAnchor.constraint(equalToConstant: 280)
            ])
        } else {
            // No unit label
            let scrollView = NSScrollView()
            scrollView.hasVerticalScroller = true
            scrollView.borderType = .bezelBorder
            scrollView.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(scrollView)
            contentView = scrollView

            let tableView = NSTableView()
            tableView.dataSource = self
            tableView.delegate = self
            tableView.allowsMultipleSelection = false
            tableView.allowsEmptySelection = false
            tableView.selectionHighlightStyle = .regular

            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("value"))
            column.width = 160
            tableView.addTableColumn(column)

            scrollView.documentView = tableView
            singleTableView = tableView
            singleScrollView = scrollView

            NSLayoutConstraint.activate([
                scrollView.widthAnchor.constraint(equalToConstant: 180),
                scrollView.heightAnchor.constraint(equalToConstant: 280)
            ])
        }

        // Select initial value
        singleTableView?.selectRowIndexes(IndexSet(integer: initialSingleIndex), byExtendingSelection: false)
    }

    private func setupDualColumn() {
        let containerStack = NSStackView()
        containerStack.orientation = .horizontal
        containerStack.spacing = 4
        containerStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(containerStack)
        contentView = containerStack

        // Minutes column
        let minContainer = NSView()
        minContainer.translatesAutoresizingMaskIntoConstraints = false
        containerStack.addArrangedSubview(minContainer)

        let minLabel = NSTextField(labelWithString: L("min"))
        minLabel.font = .systemFont(ofSize: 12)
        minLabel.alignment = .center
        minLabel.translatesAutoresizingMaskIntoConstraints = false
        minContainer.addSubview(minLabel)

        minutesScrollView = NSScrollView()
        minutesScrollView!.hasVerticalScroller = true
        minutesScrollView!.borderType = .bezelBorder
        minutesScrollView!.translatesAutoresizingMaskIntoConstraints = false
        minContainer.addSubview(minutesScrollView!)

        let minTableView = NSTableView()
        minTableView.dataSource = self
        minTableView.delegate = self
        minTableView.tag = 1 // minutes
        minTableView.allowsMultipleSelection = false
        minTableView.allowsEmptySelection = false

        let minColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("minutes"))
        minColumn.width = 60
        minTableView.addTableColumn(minColumn)

        minutesScrollView!.documentView = minTableView
        minutesTableView = minTableView

        // Seconds column
        let secContainer = NSView()
        secContainer.translatesAutoresizingMaskIntoConstraints = false
        containerStack.addArrangedSubview(secContainer)

        let secLabel = NSTextField(labelWithString: L("sec"))
        secLabel.font = .systemFont(ofSize: 12)
        secLabel.alignment = .center
        secLabel.translatesAutoresizingMaskIntoConstraints = false
        secContainer.addSubview(secLabel)

        secondsScrollView = NSScrollView()
        secondsScrollView!.hasVerticalScroller = true
        secondsScrollView!.borderType = .bezelBorder
        secondsScrollView!.translatesAutoresizingMaskIntoConstraints = false
        secContainer.addSubview(secondsScrollView!)

        let secTableView = NSTableView()
        secTableView.dataSource = self
        secTableView.delegate = self
        secTableView.tag = 2 // seconds
        secTableView.allowsMultipleSelection = false
        secTableView.allowsEmptySelection = false

        let secColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("seconds"))
        secColumn.width = 60
        secTableView.addTableColumn(secColumn)

        secondsScrollView!.documentView = secTableView
        secondsTableView = secTableView

        NSLayoutConstraint.activate([
            minLabel.topAnchor.constraint(equalTo: minContainer.topAnchor),
            minLabel.leadingAnchor.constraint(equalTo: minContainer.leadingAnchor),
            minLabel.trailingAnchor.constraint(equalTo: minContainer.trailingAnchor),

            minutesScrollView!.topAnchor.constraint(equalTo: minLabel.bottomAnchor, constant: 4),
            minutesScrollView!.leadingAnchor.constraint(equalTo: minContainer.leadingAnchor),
            minutesScrollView!.trailingAnchor.constraint(equalTo: minContainer.trailingAnchor),
            minutesScrollView!.bottomAnchor.constraint(equalTo: minContainer.bottomAnchor),
            minutesScrollView!.widthAnchor.constraint(equalToConstant: 80),
            minutesScrollView!.heightAnchor.constraint(equalToConstant: 280),

            secLabel.topAnchor.constraint(equalTo: secContainer.topAnchor),
            secLabel.leadingAnchor.constraint(equalTo: secContainer.leadingAnchor),
            secLabel.trailingAnchor.constraint(equalTo: secContainer.trailingAnchor),

            secondsScrollView!.topAnchor.constraint(equalTo: secLabel.bottomAnchor, constant: 4),
            secondsScrollView!.leadingAnchor.constraint(equalTo: secContainer.leadingAnchor),
            secondsScrollView!.trailingAnchor.constraint(equalTo: secContainer.trailingAnchor),
            secondsScrollView!.bottomAnchor.constraint(equalTo: secContainer.bottomAnchor),
            secondsScrollView!.widthAnchor.constraint(equalToConstant: 80),
            secondsScrollView!.heightAnchor.constraint(equalToConstant: 280)
        ])

        // Select and scroll to initial values
        minTableView.selectRowIndexes(IndexSet(integer: selectedMinutes), byExtendingSelection: false)
        secTableView.selectRowIndexes(IndexSet(integer: selectedSeconds), byExtendingSelection: false)
    }


    @objc private func cancelTapped() {
        view.window?.sheetParent?.endSheet(view.window!)
    }

    @objc private func doneTapped() {
        if isSingleColumn {
            if let tableView = singleTableView {
                let row = tableView.selectedRow
                if row >= 0 && row < singleValues.count {
                    completion(singleValues[row])
                }
            }
        } else {
            let totalSeconds = selectedMinutes * 60 + selectedSeconds
            completion(totalSeconds)
        }
        view.window?.sheetParent?.endSheet(view.window!)
    }

    // MARK: - Key Handling

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Esc
            cancelTapped()
            return // Consume the event, don't pass to parent
        }
        super.keyDown(with: event)
    }

    override func cancelOperation(_ sender: Any?) {
        cancelTapped()
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        // Make this window the first responder to capture Esc key
        view.window?.makeFirstResponder(view)
        // Add local event monitor to intercept Esc before parent window
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Esc
                self?.cancelTapped()
                return nil // Consume the event
            }
            return event
        }
        // Scroll to initial position after view is fully visible
        scrollToInitial()
    }

    override func viewWillDisappear() {
        super.viewWillDisappear()
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
}

extension PickerViewController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        if isSingleColumn {
            return singleValues.count
        } else {
            if tableView.tag == 1 {
                return minutes.count
            } else {
                return seconds.count
            }
        }
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        return 24
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let cell = NSTextField(frame: NSRect(x: 0, y: 0, width: tableView.tableColumns[0].width, height: tableView.rowHeight))
        cell.isEditable = false
        cell.isBordered = false
        cell.drawsBackground = false
        cell.alignment = .center
        cell.font = .systemFont(ofSize: 14)

        if isSingleColumn {
            if row < singleValues.count {
                cell.stringValue = "\(singleValues[row])"
            }
        } else if tableView.tag == 1 {
            // Minutes
            if row < minutes.count {
                cell.stringValue = "\(minutes[row])"
            }
        } else {
            // Seconds
            if row < seconds.count {
                cell.stringValue = String(format: "%02d", seconds[row])
            }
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
