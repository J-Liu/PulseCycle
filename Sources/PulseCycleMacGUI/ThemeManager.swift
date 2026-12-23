// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright © 2026 Jia Liu

import AppKit
import PulseCycleCore

/// Theme mode selection
enum AppTheme: String, CaseIterable {
    case system
    case light
    case dark

    var displayName: String {
        switch self {
        case .system: return L("settings.theme.system")
        case .light: return L("settings.theme.light")
        case .dark: return L("settings.theme.dark")
        }
    }
}

/// Manages theme detection and color resolution
class ThemeManager: NSObject {
    static let shared = ThemeManager()

    private(set) var isDarkMode: Bool = false
    private(set) var currentTheme: AppTheme = .system

    static let themeDidChangeNotification = Notification.Name("ThemeDidChangeNotification")

    private let themeKey = "app_theme"

    private override init() {
        super.init()
        loadSavedTheme()
        updateDarkMode()
        NSApp.addObserver(self, forKeyPath: "effectiveAppearance", options: .new, context: nil)
    }

    private func loadSavedTheme() {
        if let saved = UserDefaults.standard.string(forKey: themeKey),
           let theme = AppTheme(rawValue: saved) {
            currentTheme = theme
        }
    }

    func setTheme(_ theme: AppTheme) {
        currentTheme = theme
        UserDefaults.standard.set(theme.rawValue, forKey: themeKey)
        updateDarkMode()
        applyAppearance()
        NotificationCenter.default.post(name: Self.themeDidChangeNotification, object: nil)
    }

    private func applyAppearance() {
        let appearance: NSAppearance?
        switch currentTheme {
        case .system:
            appearance = nil
        case .light:
            appearance = NSAppearance(named: .aqua)
        case .dark:
            appearance = NSAppearance(named: .darkAqua)
        }

        // Update all windows
        for window in NSApp.windows {
            window.appearance = appearance
        }
    }

    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        if keyPath == "effectiveAppearance" {
            let wasDark = isDarkMode
            updateDarkMode()
            if wasDark != isDarkMode {
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: Self.themeDidChangeNotification, object: nil)
                }
            }
        }
    }

    private func updateDarkMode() {
        switch currentTheme {
        case .system:
            isDarkMode = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        case .light:
            isDarkMode = false
        case .dark:
            isDarkMode = true
        }
    }

    /// Get the appropriate color for current theme
    func color(from themeColor: ThemeColor) -> NSColor {
        let hex = isDarkMode ? themeColor.dark : themeColor.light
        return NSColor(hex: hex) ?? .controlBackgroundColor
    }
}
