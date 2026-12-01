import Foundation
import AppKit

public final class PreferencesWindowController: NSWindowController {
    private let manager = BrowserManager.shared
    
    private var workBrowserPopUp: NSPopUpButton!
    private var personalBrowserPopUp: NSPopUpButton!
    private var modePopUp: NSPopUpButton!
    private var startTimePicker: NSDatePicker!
    private var endTimePicker: NSDatePicker!
    private var dayCheckboxes: [Int: NSButton] = [:] // 1=Sun, 2=Mon...
    private var defaultStatusLabel: NSTextField!
    
    public init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 440),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "DualBrowser Preferences"
        window.center()
        window.isReleasedWhenClosed = false
        super.init(window: window)
        setupUI()
        loadValues()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        guard let contentView = window?.contentView else { return }
        
        var y: CGFloat = 390
        
        // Title
        let titleLabel = NSTextField(labelWithString: "Browser Configuration")
        titleLabel.font = NSFont.boldSystemFont(ofSize: 14)
        titleLabel.frame = NSRect(x: 24, y: y, width: 432, height: 20)
        contentView.addSubview(titleLabel)
        
        y -= 36
        // Work Browser
        let workLabel = NSTextField(labelWithString: "Work Browser:")
        workLabel.frame = NSRect(x: 24, y: y, width: 140, height: 22)
        contentView.addSubview(workLabel)
        
        workBrowserPopUp = NSPopUpButton(frame: NSRect(x: 170, y: y - 2, width: 280, height: 26), pullsDown: false)
        workBrowserPopUp.target = self
        workBrowserPopUp.action = #selector(browserSelectionChanged)
        contentView.addSubview(workBrowserPopUp)
        
        y -= 32
        // Personal Browser
        let personalLabel = NSTextField(labelWithString: "Personal Browser:")
        personalLabel.frame = NSRect(x: 24, y: y, width: 140, height: 22)
        contentView.addSubview(personalLabel)
        
        personalBrowserPopUp = NSPopUpButton(frame: NSRect(x: 170, y: y - 2, width: 280, height: 26), pullsDown: false)
        personalBrowserPopUp.target = self
        personalBrowserPopUp.action = #selector(browserSelectionChanged)
        contentView.addSubview(personalBrowserPopUp)
        
        y -= 36
        // Divider
        let sep1 = NSBox(frame: NSRect(x: 24, y: y, width: 432, height: 1))
        sep1.boxType = .separator
        contentView.addSubview(sep1)
        
        y -= 30
        // Routing Mode
        let modeLabel = NSTextField(labelWithString: "Default Routing:")
        modeLabel.frame = NSRect(x: 24, y: y, width: 140, height: 22)
        contentView.addSubview(modeLabel)
        
        modePopUp = NSPopUpButton(frame: NSRect(x: 170, y: y - 2, width: 280, height: 26), pullsDown: false)
        for mode in RoutingMode.allCases {
            modePopUp.addItem(withTitle: mode.displayName)
            modePopUp.lastItem?.representedObject = mode
        }
        modePopUp.target = self
        modePopUp.action = #selector(modeSelectionChanged)
        contentView.addSubview(modePopUp)
        
        y -= 36
        // Divider
        let sep2 = NSBox(frame: NSRect(x: 24, y: y, width: 432, height: 1))
        sep2.boxType = .separator
        contentView.addSubview(sep2)
        
        y -= 28
        // Schedule Header
        let scheduleTitle = NSTextField(labelWithString: "Work Hours (For Time-Based Mode)")
        scheduleTitle.font = NSFont.boldSystemFont(ofSize: 13)
        scheduleTitle.frame = NSRect(x: 24, y: y, width: 432, height: 18)
        contentView.addSubview(scheduleTitle)
        
        y -= 32
        // Hours from - to
        let hoursLabel = NSTextField(labelWithString: "Hours:")
        hoursLabel.frame = NSRect(x: 24, y: y, width: 60, height: 22)
        contentView.addSubview(hoursLabel)
        
        startTimePicker = NSDatePicker(frame: NSRect(x: 90, y: y - 2, width: 95, height: 26))
        startTimePicker.datePickerStyle = .textField
        startTimePicker.datePickerElements = [.hourMinute]
        startTimePicker.target = self
        startTimePicker.action = #selector(timeChanged)
        contentView.addSubview(startTimePicker)
        
        let toLabel = NSTextField(labelWithString: "to")
        toLabel.frame = NSRect(x: 195, y: y, width: 20, height: 22)
        contentView.addSubview(toLabel)
        
        endTimePicker = NSDatePicker(frame: NSRect(x: 225, y: y - 2, width: 95, height: 26))
        endTimePicker.datePickerStyle = .textField
        endTimePicker.datePickerElements = [.hourMinute]
        endTimePicker.target = self
        endTimePicker.action = #selector(timeChanged)
        contentView.addSubview(endTimePicker)
        
        y -= 34
        // Days of week
        let days = [
            (2, "Mon"),
            (3, "Tue"),
            (4, "Wed"),
            (5, "Thu"),
            (6, "Fri"),
            (7, "Sat"),
            (1, "Sun")
        ]
        var dayX: CGFloat = 24
        for (dayNum, name) in days {
            let checkbox = NSButton(checkboxWithTitle: name, target: self, action: #selector(dayCheckboxChanged))
            checkbox.frame = NSRect(x: dayX, y: y, width: 55, height: 20)
            checkbox.tag = dayNum
            contentView.addSubview(checkbox)
            dayCheckboxes[dayNum] = checkbox
            dayX += 60
        }
        
        y -= 40
        // Divider
        let sep3 = NSBox(frame: NSRect(x: 24, y: y, width: 432, height: 1))
        sep3.boxType = .separator
        contentView.addSubview(sep3)
        
        y -= 36
        // Default Browser Status
        defaultStatusLabel = NSTextField(labelWithString: "Default Web Browser:")
        defaultStatusLabel.frame = NSRect(x: 24, y: y, width: 230, height: 22)
        contentView.addSubview(defaultStatusLabel)
        
        let setDefaultBtn = NSButton(title: "Set DualBrowser as Default", target: self, action: #selector(setDefaultBrowserClicked))
        setDefaultBtn.frame = NSRect(x: 260, y: y - 4, width: 190, height: 28)
        contentView.addSubview(setDefaultBtn)
    }
    
    private func loadValues() {
        let browsers = manager.availableBrowsers()
        
        // Populate browser popups
        workBrowserPopUp.removeAllItems()
        personalBrowserPopUp.removeAllItems()
        
        for b in browsers {
            workBrowserPopUp.addItem(withTitle: b.name)
            workBrowserPopUp.lastItem?.representedObject = b.bundleId
            
            personalBrowserPopUp.addItem(withTitle: b.name)
            personalBrowserPopUp.lastItem?.representedObject = b.bundleId
        }
        
        // Select configured items
        if let idx = workBrowserPopUp.itemArray.firstIndex(where: { ($0.representedObject as? String) == manager.workBrowserBundleId }) {
            workBrowserPopUp.selectItem(at: idx)
        }
        if let idx = personalBrowserPopUp.itemArray.firstIndex(where: { ($0.representedObject as? String) == manager.personalBrowserBundleId }) {
            personalBrowserPopUp.selectItem(at: idx)
        }
        
        // Select mode
        if let idx = modePopUp.itemArray.firstIndex(where: { ($0.representedObject as? RoutingMode) == manager.routingMode }) {
            modePopUp.selectItem(at: idx)
        }
        
        // Set dates in pickers
        let cal = Calendar.current
        var comps = DateComponents()
        comps.hour = manager.workStartHour
        comps.minute = manager.workStartMinute
        if let startDate = cal.date(from: comps) {
            startTimePicker.dateValue = startDate
        }
        
        comps.hour = manager.workEndHour
        comps.minute = manager.workEndMinute
        if let endDate = cal.date(from: comps) {
            endTimePicker.dateValue = endDate
        }
        
        // Days
        let selectedDays = manager.workDays
        for (dayNum, btn) in dayCheckboxes {
            btn.state = selectedDays.contains(dayNum) ? .on : .off
        }
    }
    
    @objc private func browserSelectionChanged() {
        if let workId = workBrowserPopUp.selectedItem?.representedObject as? String {
            manager.workBrowserBundleId = workId
        }
        if let personalId = personalBrowserPopUp.selectedItem?.representedObject as? String {
            manager.personalBrowserBundleId = personalId
        }
    }
    
    @objc private func modeSelectionChanged() {
        if let mode = modePopUp.selectedItem?.representedObject as? RoutingMode {
            manager.routingMode = mode
        }
    }
    
    @objc private func timeChanged() {
        let cal = Calendar.current
        manager.workStartHour = cal.component(.hour, from: startTimePicker.dateValue)
        manager.workStartMinute = cal.component(.minute, from: startTimePicker.dateValue)
        manager.workEndHour = cal.component(.hour, from: endTimePicker.dateValue)
        manager.workEndMinute = cal.component(.minute, from: endTimePicker.dateValue)
    }
    
    @objc private func dayCheckboxChanged() {
        var days: [Int] = []
        for (dayNum, btn) in dayCheckboxes {
            if btn.state == .on {
                days.append(dayNum)
            }
        }
        manager.workDays = days
    }
    
    @objc private func setDefaultBrowserClicked() {
        if #available(macOS 12.0, *) {
            NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpenURLsWithScheme: "http") { error in
                if error != nil {
                    self.openSystemSettings()
                }
            }
            NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpenURLsWithScheme: "https") { _ in }
        } else {
            openSystemSettings()
        }
    }
    
    private func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
