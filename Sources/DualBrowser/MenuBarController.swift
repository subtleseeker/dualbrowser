import Foundation
import AppKit

public final class MenuBarController: NSObject, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let manager = BrowserManager.shared
    private var preferencesWindowController: PreferencesWindowController?
    
    public override init() {
        super.init()
        setupStatusItem()
        setupNotifications()
        updateDisplay()
    }
    
    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        rebuildMenu()
    }
    
    private func setupNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleStateChanged),
            name: BrowserManager.didChangeNotification,
            object: nil
        )
    }
    
    @objc private func handleStateChanged() {
        DispatchQueue.main.async { [weak self] in
            self?.updateDisplay()
            self?.rebuildMenu()
        }
    }
    
    @objc private func statusItemClicked() {
        rebuildMenu()
        statusItem.menu?.popUp(positioning: nil, at: NSPoint(x: 0, y: statusItem.button?.bounds.height ?? 22), in: statusItem.button)
    }
    
    private func updateDisplay() {
        guard let button = statusItem.button else { return }
        
        // System symbol
        if #available(macOS 11.0, *) {
            let symbolName: String
            if manager.temporaryOverrideBundleId != nil {
                symbolName = "clock.badge.checkmark"
            } else {
                switch manager.routingMode {
                case .lastActive:
                    symbolName = "arrow.triangle.swap"
                case .timeBased:
                    symbolName = "clock"
                case .work:
                    symbolName = "briefcase"
                case .personal:
                    symbolName = "house"
                }
            }
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
            button.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "DualBrowser")?.withSymbolConfiguration(config)
        }
        
        let target = manager.targetBrowserInfo()?.name ?? "Browser"
        // Truncate long names for menubar elegance
        let shortName = target.replacingOccurrences(of: " Browser", with: "")
        button.title = " \(shortName)"
        button.toolTip = "DualBrowser: Currently targeting \(target)\nMode: \(manager.routingMode.displayName)"
    }
    
    private func rebuildMenu() {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        
        let currentTarget = manager.targetBrowserInfo()?.name ?? "Unknown"
        let currentMode = manager.routingMode
        
        // 1. Current Status Header
        let statusTitle = "Target: \(currentTarget)"
        let statusItem = NSMenuItem(title: statusTitle, action: nil, keyEquivalent: "")
        statusItem.isEnabled = false
        menu.addItem(statusItem)
        
        if let overrideId = manager.temporaryOverrideBundleId,
           let overrideName = manager.browser(for: overrideId)?.name,
           let expiry = manager.temporaryOverrideExpiry {
            let formatter = RelativeDateTimeFormatter()
            formatter.unitsStyle = .short
            let rel = formatter.localizedString(for: expiry, relativeTo: Date())
            let sub = NSMenuItem(title: "⏱️ Temporary override: \(overrideName) (\(rel))", action: nil, keyEquivalent: "")
            sub.isEnabled = false
            menu.addItem(sub)
            
            let clearItem = NSMenuItem(title: "✕ Clear Override", action: #selector(clearOverrideClicked), keyEquivalent: "")
            clearItem.target = self
            menu.addItem(clearItem)
        }
        
        menu.addItem(NSMenuItem.separator())
        
        // 2. Quick Switch / One-click overrides
        let workName = manager.browser(for: manager.workBrowserBundleId)?.name ?? "Work"
        let personalName = manager.browser(for: manager.personalBrowserBundleId)?.name ?? "Personal"
        
        let switchPersonal = NSMenuItem(title: "🏠 Switch to Personal (\(personalName))", action: #selector(switchPersonalClicked), keyEquivalent: "p")
        switchPersonal.keyEquivalentModifierMask = [.control, .option]
        switchPersonal.target = self
        menu.addItem(switchPersonal)
        
        let switchWork = NSMenuItem(title: "💼 Switch to Work (\(workName))", action: #selector(switchWorkClicked), keyEquivalent: "w")
        switchWork.keyEquivalentModifierMask = [.control, .option]
        switchWork.target = self
        menu.addItem(switchWork)
        
        // Submenu: Temporary overrides
        let tempMenu = NSMenu()
        let durations = [
            ("30 Minutes", 30),
            ("1 Hour", 60),
            ("2 Hours", 120),
            ("Until Tomorrow", 720)
        ]
        
        for (label, mins) in durations {
            let itemP = NSMenuItem(title: "Personal for \(label)", action: #selector(tempOverrideClicked(_:)), keyEquivalent: "")
            itemP.target = self
            itemP.representedObject = ("personal", mins)
            tempMenu.addItem(itemP)
        }
        tempMenu.addItem(NSMenuItem.separator())
        for (label, mins) in durations {
            let itemW = NSMenuItem(title: "Work for \(label)", action: #selector(tempOverrideClicked(_:)), keyEquivalent: "")
            itemW.target = self
            itemW.representedObject = ("work", mins)
            tempMenu.addItem(itemW)
        }
        
        let tempItem = NSMenuItem(title: "⏱️ Temporary Mode...", action: nil, keyEquivalent: "")
        tempItem.submenu = tempMenu
        menu.addItem(tempItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // 3. Routing Modes
        let modeHeader = NSMenuItem(title: "Routing Mode:", action: nil, keyEquivalent: "")
        modeHeader.isEnabled = false
        menu.addItem(modeHeader)
        
        let lastActiveItem = NSMenuItem(title: "Follow Last Active (Auto)", action: #selector(setModeClicked(_:)), keyEquivalent: "")
        lastActiveItem.target = self
        lastActiveItem.representedObject = RoutingMode.lastActive
        lastActiveItem.state = (currentMode == .lastActive && manager.temporaryOverrideBundleId == nil) ? .on : .off
        menu.addItem(lastActiveItem)
        
        let scheduleDesc = "Time-Based Schedule (\(manager.isWorkHoursNow ? "Work" : "Personal"))"
        let timeItem = NSMenuItem(title: scheduleDesc, action: #selector(setModeClicked(_:)), keyEquivalent: "")
        timeItem.target = self
        timeItem.representedObject = RoutingMode.timeBased
        timeItem.state = (currentMode == .timeBased && manager.temporaryOverrideBundleId == nil) ? .on : .off
        menu.addItem(timeItem)
        
        let forceWorkItem = NSMenuItem(title: "Always Work (\(workName))", action: #selector(setModeClicked(_:)), keyEquivalent: "")
        forceWorkItem.target = self
        forceWorkItem.representedObject = RoutingMode.work
        forceWorkItem.state = (currentMode == .work && manager.temporaryOverrideBundleId == nil) ? .on : .off
        menu.addItem(forceWorkItem)
        
        let forcePersonalItem = NSMenuItem(title: "Always Personal (\(personalName))", action: #selector(setModeClicked(_:)), keyEquivalent: "")
        forcePersonalItem.target = self
        forcePersonalItem.representedObject = RoutingMode.personal
        forcePersonalItem.state = (currentMode == .personal && manager.temporaryOverrideBundleId == nil) ? .on : .off
        menu.addItem(forcePersonalItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // 4. Default Browser & Settings
        let defaultItem = NSMenuItem(title: "Set as Default Web Browser...", action: #selector(setDefaultBrowserClicked), keyEquivalent: "")
        defaultItem.target = self
        menu.addItem(defaultItem)
        
        let prefItem = NSMenuItem(title: "Preferences...", action: #selector(openPreferencesClicked), keyEquivalent: ",")
        prefItem.target = self
        menu.addItem(prefItem)
        
        menu.addItem(NSMenuItem.separator())
        
        let quitItem = NSMenuItem(title: "Quit DualBrowser", action: #selector(quitClicked), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        
        self.statusItem.menu = menu
    }
    
    // MARK: - Actions
    
    @objc private func clearOverrideClicked() {
        manager.clearTemporaryOverride()
    }
    
    @objc private func switchPersonalClicked() {
        manager.clearTemporaryOverride()
        manager.routingMode = .personal
    }
    
    @objc private func switchWorkClicked() {
        manager.clearTemporaryOverride()
        manager.routingMode = .work
    }
    
    @objc private func tempOverrideClicked(_ sender: NSMenuItem) {
        guard let (type, mins) = sender.representedObject as? (String, Int) else { return }
        let bundleId = (type == "work") ? manager.workBrowserBundleId : manager.personalBrowserBundleId
        manager.setTemporaryOverride(bundleId: bundleId, durationMinutes: mins)
    }
    
    @objc private func setModeClicked(_ sender: NSMenuItem) {
        guard let mode = sender.representedObject as? RoutingMode else { return }
        manager.clearTemporaryOverride()
        manager.routingMode = mode
    }
    
    @objc private func setDefaultBrowserClicked() {
        if #available(macOS 12.0, *) {
            NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpenURLsWithScheme: "http") { error in
                if let error = error {
                    print("Error setting http default: \(error.localizedDescription)")
                    // Open System Settings fallback
                    self.openSystemSettingsDefaultBrowser()
                }
            }
            NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpenURLsWithScheme: "https") { _ in }
        } else {
            openSystemSettingsDefaultBrowser()
        }
    }
    
    private func openSystemSettingsDefaultBrowser() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension") {
            NSWorkspace.shared.open(url)
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
        }
    }
    
    @objc private func openPreferencesClicked() {
        if preferencesWindowController == nil {
            preferencesWindowController = PreferencesWindowController()
        }
        preferencesWindowController?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    @objc private func quitClicked() {
        NSApplication.shared.terminate(nil)
    }
}
