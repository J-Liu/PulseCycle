// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright © 2026 Jia Liu

import AppKit
import PulseCycleCore

/// Custom button with solid red background, adapts to dark mode
class RedButton: NSButton {
    private var isDarkMode: Bool {
        ThemeManager.shared.isDarkMode
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupThemeObserver()
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupThemeObserver()
    }

    private func setupThemeObserver() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(themeDidChange),
            name: ThemeManager.themeDidChangeNotification,
            object: nil
        )
    }

    @objc private func themeDidChange() {
        needsDisplay = true
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func draw(_ dirtyRect: NSRect) {
        let isEnabled = self.isEnabled

        // Draw background
        if isEnabled {
            let bgColor: NSColor = isDarkMode ? NSColor(red: 0.5, green: 0.15, blue: 0.15, alpha: 1.0) : .systemRed
            bgColor.setFill()
        } else {
            NSColor.systemGray.withAlphaComponent(0.5).setFill()
        }
        bounds.fill()

        // Draw border
        if isEnabled {
            let borderColor: NSColor = isDarkMode ? NSColor(white: 0.4, alpha: 1.0) : .white
            borderColor.setStroke()
        } else {
            NSColor.gray.setStroke()
        }
        let cornerRadius: CGFloat = layer?.cornerRadius ?? 10
        let borderPath = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: cornerRadius, yRadius: cornerRadius)
        borderPath.lineWidth = 2
        borderPath.stroke()

        // Draw title
        let titleStr = title
        if !titleStr.isEmpty {
            let style = NSMutableParagraphStyle()
            style.alignment = .center

            let textColor: NSColor
            if isEnabled {
                textColor = isDarkMode ? NSColor(white: 0.85, alpha: 1.0) : .white
            } else {
                textColor = .gray.withAlphaComponent(0.6)
            }

            let attrs: [NSAttributedString.Key: Any] = [
                .foregroundColor: textColor,
                .font: font ?? NSFont.systemFont(ofSize: 20, weight: .bold),
                .paragraphStyle: style
            ]

            let size = titleStr.size(withAttributes: attrs)
            let rect = NSRect(
                x: (bounds.width - size.width) / 2,
                y: (bounds.height - size.height) / 2,
                width: size.width,
                height: size.height
            )
            titleStr.draw(in: rect, withAttributes: attrs)
        }
    }
}

/// Main view controller for the timer display.
final class MainViewController: NSViewController {

    // MARK: - UI Elements

    // Header
    private var workLabel: NSTextField!
    private var workTimeLabel: NSTextField!
    private var profileLabel: NSTextField!
    private var restLabel: NSTextField!
    private var restTimeLabel: NSTextField!
    private var headerView: NSView!

    // Timer container (upper 65%)
    private var timerContainer: NSView!
    private var timerLabel: NSTextField!
    private var roundLabel: NSTextField!
    private var buttonsView: NSView!
    private var goButton: NSButton!
    private var settingsButton: NSButton!
    private var resetButton: NSButton!

    // Heart rate container (lower 35%)
    private var heartRateContainer: NSView!
    private var heartRateLabel: NSTextField!
    private var connectionLabel: NSTextField!
    private var addButton: NSButton!

    // MARK: - State

    static let sharedHeartRateMonitor = HeartRateMonitor()

    private var engine: IntervalEngine?
    private var currentProfile: WorkoutProfile { ProfileManager.shared.currentProfile }
    private var heartRateMonitor: HeartRateMonitor { Self.sharedHeartRateMonitor }
    private var isProfileListPresented = false
    private var isRunning = false
    private var hasReset = true
    private var heartRateState: HeartRateMonitorState = .idle
    private var isPreparing = false
    private var isCountdownPaused = false
    private var prepareCountdown = 0
    private var prepareTimer: Timer?

    /// Whether settings can be edited (timer not running)
    var canEditSettings: Bool {
        !isRunning && (engine == nil || engine?.phase == .finished || hasReset)
    }

    // MARK: - Lifecycle

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 500, height: 900))
        view.wantsLayer = true
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        heartRateMonitor.delegate = self
        setupUI()
        updateUI()

        // Listen for profile changes
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(profileChanged),
            name: .profileChanged,
            object: nil
        )

        // Listen for theme changes
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(themeChanged),
            name: ThemeManager.themeDidChangeNotification,
            object: nil
        )

        // Listen for language changes
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(languageChanged),
            name: .languageChanged,
            object: nil
        )
    }

    @objc private func profileChanged() {
        updateUI()
    }

    @objc private func themeChanged() {
        updateBackgroundColor(for: engine?.phase)
    }

    @objc private func languageChanged() {
        updateLabels()
    }

    private func updateLabels() {
        workLabel.stringValue = L("main.work")
        restLabel.stringValue = L("main.rest")
        settingsButton.title = L("main.button.settings")
        resetButton.title = L("main.button.reset")

        // Update go button
        updateGoButton()

        // Update profile label
        profileLabel.stringValue = currentProfile.name + " ▼"

        // If preparing, show READY and keep countdown number
        if isPreparing {
            roundLabel.stringValue = L("main.timer.ready")
        } else if let phase = engine?.phase {
            switch phase {
            case .warmUp:
                roundLabel.stringValue = L("main.warmUp")
            case .work, .rest:
                roundLabel.stringValue = String(format: L("main.round"), engine?.currentRound ?? 1)
            case .coolDown:
                roundLabel.stringValue = L("main.coolDown")
            case .finished:
                roundLabel.stringValue = L("main.finished")
            }
        } else {
            roundLabel.stringValue = L("main.timer.ready")
        }

        // Update connection label
        updateConnectionLabel()
    }

    // MARK: - Setup

    private func setupUI() {
        setupTimerContainer()
        setupHeaderView()
        setupTimerArea()
        setupButtons()
        setupHeartRateArea()
    }

    private func setupTimerContainer() {
        timerContainer = NSView()
        timerContainer.wantsLayer = true
        timerContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(timerContainer)

        NSLayoutConstraint.activate([
            timerContainer.topAnchor.constraint(equalTo: view.topAnchor),
            timerContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            timerContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            timerContainer.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.65),
        ])
    }

    private func setupHeaderView() {
        headerView = NSView()
        headerView.wantsLayer = true
        headerView.translatesAutoresizingMaskIntoConstraints = false
        timerContainer.addSubview(headerView)

        // Work label and time
        workLabel = NSTextField(labelWithString: L("main.work"))
        workLabel.font = NSFont.systemFont(ofSize: 20, weight: .bold)
        workLabel.alignment = .left
        workLabel.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(workLabel)

        workTimeLabel = NSTextField(labelWithString: "2:00")
        workTimeLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 20, weight: .bold)
        workTimeLabel.alignment = .left
        workTimeLabel.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(workTimeLabel)

        // Profile label with dropdown indicator
        profileLabel = NSTextField(labelWithString: "Amateur Boxing ▼")
        profileLabel.font = NSFont.systemFont(ofSize: 22, weight: .bold)
        profileLabel.alignment = .center
        profileLabel.translatesAutoresizingMaskIntoConstraints = false
        profileLabel.isSelectable = false
        profileLabel.isEditable = false
        headerView.addSubview(profileLabel)

        // Add click gesture to profile label
        let profileClick = NSClickGestureRecognizer(target: self, action: #selector(profileTapped))
        profileLabel.addGestureRecognizer(profileClick)

        // Rest label and time
        restLabel = NSTextField(labelWithString: L("main.rest"))
        restLabel.font = NSFont.systemFont(ofSize: 20, weight: .bold)
        restLabel.alignment = .right
        restLabel.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(restLabel)

        restTimeLabel = NSTextField(labelWithString: "1:00")
        restTimeLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 20, weight: .bold)
        restTimeLabel.alignment = .right
        restTimeLabel.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(restTimeLabel)

        NSLayoutConstraint.activate([
            headerView.topAnchor.constraint(equalTo: timerContainer.topAnchor, constant: 48),
            headerView.leadingAnchor.constraint(equalTo: timerContainer.leadingAnchor, constant: 32),
            headerView.trailingAnchor.constraint(equalTo: timerContainer.trailingAnchor, constant: -32),
            headerView.heightAnchor.constraint(equalToConstant: 60),

            workLabel.leadingAnchor.constraint(equalTo: headerView.leadingAnchor),
            workLabel.topAnchor.constraint(equalTo: headerView.topAnchor, constant: 8),

            workTimeLabel.leadingAnchor.constraint(equalTo: headerView.leadingAnchor),
            workTimeLabel.topAnchor.constraint(equalTo: workLabel.bottomAnchor, constant: 4),

            profileLabel.centerXAnchor.constraint(equalTo: headerView.centerXAnchor),
            profileLabel.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),

            restLabel.trailingAnchor.constraint(equalTo: headerView.trailingAnchor),
            restLabel.topAnchor.constraint(equalTo: headerView.topAnchor, constant: 8),

            restTimeLabel.trailingAnchor.constraint(equalTo: headerView.trailingAnchor),
            restTimeLabel.topAnchor.constraint(equalTo: restLabel.bottomAnchor, constant: 4),
        ])
    }

    private func setupTimerArea() {
        // Timer display
        timerLabel = NSTextField(labelWithString: "00:00")
        timerLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 140, weight: .bold)
        timerLabel.alignment = .center
        timerLabel.translatesAutoresizingMaskIntoConstraints = false
        timerContainer.addSubview(timerLabel)

        // Round label
        roundLabel = NSTextField(labelWithString: "")
        roundLabel.font = NSFont.systemFont(ofSize: 24, weight: .bold)
        roundLabel.alignment = .center
        roundLabel.translatesAutoresizingMaskIntoConstraints = false
        timerContainer.addSubview(roundLabel)

        NSLayoutConstraint.activate([
            timerLabel.centerXAnchor.constraint(equalTo: timerContainer.centerXAnchor),
            timerLabel.centerYAnchor.constraint(equalTo: timerContainer.centerYAnchor, constant: -20),
            timerLabel.leadingAnchor.constraint(lessThanOrEqualTo: timerContainer.leadingAnchor, constant: 16),
            timerLabel.trailingAnchor.constraint(lessThanOrEqualTo: timerContainer.trailingAnchor, constant: -16),

            roundLabel.centerXAnchor.constraint(equalTo: timerContainer.centerXAnchor),
            roundLabel.topAnchor.constraint(equalTo: timerLabel.bottomAnchor, constant: 20),
        ])
    }

    private func setupButtons() {
        buttonsView = NSView()
        buttonsView.translatesAutoresizingMaskIntoConstraints = false
        timerContainer.addSubview(buttonsView)

        // Go button - larger, red background, white text, white border
        goButton = RedButton(title: L("main.button.go"), target: self, action: #selector(goTapped))
        goButton.font = NSFont.systemFont(ofSize: 28, weight: .bold)
        goButton.wantsLayer = true
        goButton.layer?.cornerRadius = 12
        goButton.translatesAutoresizingMaskIntoConstraints = false
        buttonsView.addSubview(goButton)

        // Settings button - left side
        settingsButton = RedButton(title: L("main.button.settings"), target: self, action: #selector(settingsTapped))
        settingsButton.font = NSFont.systemFont(ofSize: 20, weight: .bold)
        settingsButton.wantsLayer = true
        settingsButton.layer?.cornerRadius = 10
        settingsButton.translatesAutoresizingMaskIntoConstraints = false
        buttonsView.addSubview(settingsButton)

        // Reset button - right side
        resetButton = RedButton(title: L("main.button.reset"), target: self, action: #selector(resetTapped))
        resetButton.font = NSFont.systemFont(ofSize: 20, weight: .bold)
        resetButton.wantsLayer = true
        resetButton.layer?.cornerRadius = 10
        resetButton.translatesAutoresizingMaskIntoConstraints = false
        buttonsView.addSubview(resetButton)

        NSLayoutConstraint.activate([
            buttonsView.leadingAnchor.constraint(equalTo: timerContainer.leadingAnchor),
            buttonsView.trailingAnchor.constraint(equalTo: timerContainer.trailingAnchor),
            buttonsView.bottomAnchor.constraint(equalTo: timerContainer.bottomAnchor),
            buttonsView.heightAnchor.constraint(equalToConstant: 120),

            goButton.centerXAnchor.constraint(equalTo: buttonsView.centerXAnchor),
            goButton.topAnchor.constraint(equalTo: buttonsView.topAnchor, constant: 12),
            goButton.widthAnchor.constraint(equalToConstant: 140),
            goButton.heightAnchor.constraint(equalToConstant: 56),

            settingsButton.leadingAnchor.constraint(equalTo: buttonsView.leadingAnchor, constant: 24),
            settingsButton.centerYAnchor.constraint(equalTo: goButton.centerYAnchor),
            settingsButton.widthAnchor.constraint(equalToConstant: 100),
            settingsButton.heightAnchor.constraint(equalToConstant: 48),

            resetButton.trailingAnchor.constraint(equalTo: buttonsView.trailingAnchor, constant: -24),
            resetButton.centerYAnchor.constraint(equalTo: goButton.centerYAnchor),
            resetButton.widthAnchor.constraint(equalToConstant: 100),
            resetButton.heightAnchor.constraint(equalToConstant: 48),
        ])
    }

    private func setupHeartRateArea() {
        heartRateContainer = NSView()
        heartRateContainer.wantsLayer = true
        heartRateContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(heartRateContainer)

        heartRateLabel = NSTextField(labelWithString: "--")
        heartRateLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 140, weight: .bold)
        heartRateLabel.alignment = .center
        heartRateLabel.translatesAutoresizingMaskIntoConstraints = false
        heartRateContainer.addSubview(heartRateLabel)

        connectionLabel = NSTextField(labelWithString: L("Disconnected"))
        connectionLabel.font = .systemFont(ofSize: 16)
        connectionLabel.textColor = .secondaryLabelColor
        connectionLabel.alignment = .center
        connectionLabel.translatesAutoresizingMaskIntoConstraints = false

        // Add button (+) - shown when disconnected
        addButton = NSButton(title: "+", target: self, action: #selector(addButtonTapped))
        addButton.font = .systemFont(ofSize: 24, weight: .bold)
        addButton.bezelStyle = .inline
        addButton.isBordered = false
        addButton.title = "+"
        addButton.contentTintColor = .systemYellow
        addButton.translatesAutoresizingMaskIntoConstraints = false

        // Connection stack
        let connectionStack = NSStackView(views: [connectionLabel, addButton])
        connectionStack.orientation = .horizontal
        connectionStack.alignment = .centerY
        connectionStack.spacing = 8
        connectionStack.translatesAutoresizingMaskIntoConstraints = false
        heartRateContainer.addSubview(connectionStack)

        // Click on connection stack to connect/disconnect
        let stackClick = NSClickGestureRecognizer(target: self, action: #selector(connectionStackTapped))
        connectionStack.addGestureRecognizer(stackClick)

        NSLayoutConstraint.activate([
            heartRateContainer.topAnchor.constraint(equalTo: timerContainer.bottomAnchor),
            heartRateContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            heartRateContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            heartRateContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            heartRateLabel.centerXAnchor.constraint(equalTo: heartRateContainer.centerXAnchor),
            heartRateLabel.centerYAnchor.constraint(equalTo: heartRateContainer.centerYAnchor, constant: -20),

            connectionStack.centerXAnchor.constraint(equalTo: heartRateContainer.centerXAnchor),
            connectionStack.topAnchor.constraint(equalTo: heartRateLabel.bottomAnchor, constant: 16),
        ])
    }

    @objc private func connectionStackTapped() {
        let monitor = heartRateMonitor
        if monitor.connectedDeviceName != nil {
            // Connected: disconnect
            monitor.disconnect()
        } else {
            // Disconnected: auto-connect
            monitor.autoConnect()
        }
    }

    @objc private func addButtonTapped() {
        heartRateMonitor.autoConnect()
    }

    // MARK: - Actions

    @objc private func goTapped() {
        // If workout finished, reset and start countdown
        if engine?.phase == .finished {
            resetTapped()
            if currentProfile.prepareCountingSoundEnabled {
                startCountdown()
            } else {
                startEngine()
            }
            updateGoButton()
            return
        }

        if isRunning {
            engine?.pause()
            isRunning = false
        } else if isPreparing {
            if isCountdownPaused {
                // Resume countdown
                resumeCountdown()
            } else {
                // Pause countdown
                pauseCountdown()
            }
        } else {
            if hasReset && currentProfile.prepareCountingSoundEnabled {
                startCountdown()
            } else {
                startEngine()
            }
        }
        updateGoButton()
    }

    private func startEngine() {
        if engine == nil {
            let config = WorkoutConfig(
                warmUpSeconds: currentProfile.warmUpEnabled ? currentProfile.warmUpSeconds : 0,
                workSeconds: currentProfile.workSeconds,
                restSeconds: currentProfile.restSeconds,
                rounds: currentProfile.rounds,
                coolDownSeconds: currentProfile.coolDownEnabled ? currentProfile.coolDownSeconds : 0
            )
            engine = IntervalEngine(config: config)
            engine?.delegate = self
        }
        engine?.start()
        isRunning = true
        hasReset = false
    }

    private func startCountdown() {
        isPreparing = true
        isCountdownPaused = false
        prepareCountdown = currentProfile.prepareTime
        timerLabel.stringValue = String(prepareCountdown)
        roundLabel.stringValue = L("main.timer.ready")
        updateBackgroundColor(for: nil)

        prepareTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }

            SoundManager.shared.playCountdownBeep()
            self.prepareCountdown -= 1
            self.timerLabel.stringValue = String(self.prepareCountdown)

            if self.prepareCountdown == 0 {
                timer.invalidate()
                self.prepareTimer = nil
                self.isPreparing = false
                self.isCountdownPaused = false
                self.startEngine()
                self.updateGoButton()
            }
        }
        prepareTimer?.fire()
    }

    private func pauseCountdown() {
        prepareTimer?.invalidate()
        prepareTimer = nil
        isCountdownPaused = true
    }

    private func resumeCountdown() {
        isCountdownPaused = false
        prepareTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }

            SoundManager.shared.playCountdownBeep()
            self.prepareCountdown -= 1
            self.timerLabel.stringValue = String(self.prepareCountdown)

            if self.prepareCountdown == 0 {
                timer.invalidate()
                self.prepareTimer = nil
                self.isPreparing = false
                self.isCountdownPaused = false
                self.startEngine()
                self.updateGoButton()
            }
        }
        prepareTimer?.fire()
    }

    @objc private func resetTapped() {
        engine?.reset()
        engine = nil
        isRunning = false
        hasReset = true
        updateUI()
        updateGoButton()
    }

    @objc private func settingsTapped() {
        guard let appDelegate = NSApp.delegate as? AppDelegate else { return }
        appDelegate.openSettingsWindow(allowConfigTabs: canEditSettings)
    }

    @objc private func profileTapped() {
        showProfileSelector()
    }

    private func showProfileSelector() {
        isProfileListPresented = true
        updateProfileArrow()

        let menu = NSMenu()
        let profiles = ProfileManager.shared.profiles
        let currentIndex = ProfileManager.shared.currentProfileIndex

        for (index, profile) in profiles.enumerated() {
            let item = NSMenuItem(title: profile.name, action: #selector(selectProfile(_:)), keyEquivalent: "")
            item.tag = index
            item.state = index == currentIndex ? .on : .off
            item.target = self
            menu.addItem(item)
        }

        let point = NSPoint(x: profileLabel.bounds.midX, y: profileLabel.bounds.minY - 4)
        menu.popUp(positioning: nil, at: point, in: profileLabel)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.isProfileListPresented = false
            self?.updateProfileArrow()
        }
    }

    @objc private func selectProfile(_ item: NSMenuItem) {
        ProfileManager.shared.selectProfile(at: item.tag)
        engine = nil
        isRunning = false
        hasReset = true
        updateUI()
        updateGoButton()
    }

    private func updateProfileArrow() {
        let arrow = isProfileListPresented ? "▲" : "▼"
        profileLabel.stringValue = "\(currentProfile.name) \(arrow)"
    }

    private func updateGoButton() {
        if isPreparing && !isCountdownPaused {
            goButton.title = L("main.button.pause")
        } else if isPreparing && isCountdownPaused {
            goButton.title = L("main.button.resume")
        } else if isRunning {
            goButton.title = L("main.button.pause")
        } else if engine?.phase == .finished {
            goButton.title = L("main.button.go")
        } else if hasReset {
            goButton.title = L("main.button.go")
        } else {
            goButton.title = L("main.button.resume")
        }
        updateSettingsButton()
    }

    private func updateSettingsButton() {
        let enabled = canEditSettings
        settingsButton.isEnabled = enabled
        settingsButton.needsDisplay = true
        // Update menu item state
        (NSApp.delegate as? AppDelegate)?.updateSettingsMenuItem(enabled: enabled)
    }

    private func formatTime(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d", minutes, secs)
    }

    // MARK: - UI Updates

    private func updateUI() {
        updateProfileArrow()
        workTimeLabel.stringValue = formatTime(currentProfile.workSeconds)
        restTimeLabel.stringValue = formatTime(currentProfile.restSeconds)

        guard let engine = engine else {
            timerLabel.stringValue = formatTime(currentProfile.workSeconds)
            roundLabel.stringValue = ""
            updateBackgroundColor(for: nil)
            return
        }

        timerLabel.stringValue = formatTime(engine.remainingSeconds)

        switch engine.phase {
        case .warmUp:
            roundLabel.stringValue = L("main.warmUp")
        case .work, .rest:
            roundLabel.stringValue = String(format: L("main.round"), engine.currentRound)
        case .coolDown:
            roundLabel.stringValue = L("main.coolDown")
        case .finished:
            roundLabel.stringValue = L("main.finished")
        }

        updateBackgroundColor(for: engine.phase)
    }

    private func updateBackgroundColor(for phase: IntervalPhase?) {
        let timerColor: NSColor

        if let phase = phase {
            switch phase {
            case .warmUp:
                timerColor = ThemeManager.shared.color(from: currentProfile.warmUpColor)
            case .work:
                timerColor = ThemeManager.shared.color(from: currentProfile.workColor)
            case .rest:
                timerColor = ThemeManager.shared.color(from: currentProfile.restColor)
            case .coolDown:
                timerColor = ThemeManager.shared.color(from: currentProfile.coolDownColor)
            case .finished:
                timerColor = .controlBackgroundColor
            }
        } else {
            timerColor = ThemeManager.shared.color(from: currentProfile.prepareColor)
        }

        let heartRateColor = ThemeManager.shared.color(from: currentProfile.heartRateColor)

        headerView.layer?.backgroundColor = timerColor.cgColor
        timerContainer.layer?.backgroundColor = timerColor.cgColor
        heartRateContainer.layer?.backgroundColor = heartRateColor.cgColor
    }
}

// MARK: - IntervalEngineDelegate

extension MainViewController: IntervalEngineDelegate {
    func engineDidUpdateState(_ engine: IntervalEngine) {
        DispatchQueue.main.async { [weak self] in
            self?.updateUI()
        }
    }

    func engineDidTransitionToPhase(_ engine: IntervalEngine, phase: IntervalPhase) {}

    func engineDidEndPhase(_ engine: IntervalEngine, phase: IntervalPhase) {}

    func engineDidPlaySound(_ engine: IntervalEngine, sound: String) {
        DispatchQueue.main.async {
            SoundManager.shared.playSound(sound)
        }
    }

    func engineDidSpeak(_ engine: IntervalEngine, text: String) {
        DispatchQueue.main.async {
            VoiceManager.shared.speak(text)
        }
    }

    func engineDidFinish(_ engine: IntervalEngine) {
        DispatchQueue.main.async { [weak self] in
            self?.isRunning = false
            self?.updateUI()
            self?.updateGoButton()
        }
    }
}

// MARK: - HeartRateMonitorDelegate

extension MainViewController: HeartRateMonitorDelegate {
    func heartRateMonitor(_ monitor: HeartRateMonitor, didUpdateHeartRate bpm: Int) {
        DispatchQueue.main.async { [weak self] in
            self?.heartRateLabel.stringValue = "\(bpm)"
        }
    }

    func heartRateMonitor(_ monitor: HeartRateMonitor, didChangeState state: HeartRateMonitorState) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.heartRateState = state
            self.updateConnectionLabel()
        }
    }

    private func updateConnectionLabel() {
        switch heartRateState {
        case .idle:
            connectionLabel.stringValue = L("Disconnected")
            heartRateLabel.stringValue = "--"
            addButton.isHidden = false
        case .scanning:
            connectionLabel.stringValue = L("Scanning") + "…"
            addButton.isHidden = true
        case .connecting:
            if let deviceName = heartRateMonitor.connectedDeviceName {
                connectionLabel.stringValue = "\(L("Connecting"))… \(deviceName)"
            } else {
                connectionLabel.stringValue = L("Connecting") + "…"
            }
            addButton.isHidden = true
        case .connected:
            if let name = heartRateMonitor.connectedDeviceName {
                connectionLabel.stringValue = name
            }
            addButton.isHidden = true
        case .disconnected:
            connectionLabel.stringValue = L("Disconnected")
            heartRateLabel.stringValue = "--"
            addButton.isHidden = false
        }
    }

    func heartRateMonitor(_ monitor: HeartRateMonitor, didConnectDevice name: String) {
        DispatchQueue.main.async { [weak self] in
            self?.connectionLabel.stringValue = name
            self?.addButton.isHidden = true
        }
    }

    func heartRateMonitor(_ monitor: HeartRateMonitor, didFailWithError error: Error) {
        DispatchQueue.main.async { [weak self] in
            self?.connectionLabel.stringValue = L("Error")
            self?.addButton.isHidden = false
        }
    }
}
