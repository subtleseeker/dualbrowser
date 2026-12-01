import Foundation
import AppKit

public func logDB(_ message: String) {
    let line = "[\(Date())] \(message)\n"
    if let data = line.data(using: .utf8) {
        let path = "/tmp/dualbrowser.log"
        if let handle = FileHandle(forWritingAtPath: path) {
            handle.seekToEndOfFile()
            handle.write(data)
            handle.closeFile()
        } else {
            try? data.write(to: URL(fileURLWithPath: path))
        }
    }
}

public enum RoutingMode: String, CaseIterable, Codable {
    case lastActive = "lastActive"
    case timeBased = "timeBased"
    case work = "work"
    case personal = "personal"
    
    public var displayName: String {
        switch self {
        case .lastActive:
            return "Follow Last Active (Auto)"
        case .timeBased:
            return "Time-Based Schedule"
        case .work:
            return "Always Work Browser"
        case .personal:
            return "Always Personal Browser"
        }
    }
}

public struct BrowserInfo: Identifiable, Hashable {
    public var id: String { bundleId }
    public let name: String
    public let bundleId: String
    public let url: URL
    
    public init(name: String, bundleId: String, url: URL) {
        self.name = name
        self.bundleId = bundleId
        self.url = url
    }
}

public final class BrowserManager: NSObject {
    public static let shared = BrowserManager()
    
    public static let didChangeNotification = Notification.Name("BrowserManagerDidChangeNotification")
    
    private let defaults = UserDefaults.standard
    
    // Keys
    private let kWorkBundleId = "workBrowserBundleId"
    private let kPersonalBundleId = "personalBrowserBundleId"
    private let kRoutingMode = "routingMode"
    private let kLastActiveBundleId = "lastActiveBundleId"
    private let kWorkStartHour = "workStartHour"
    private let kWorkStartMinute = "workStartMinute"
    private let kWorkEndHour = "workEndHour"
    private let kWorkEndMinute = "workEndMinute"
    private let kWorkDays = "workDays" // 1=Sun, 2=Mon, ..., 7=Sat
    private let kTempOverrideBundleId = "tempOverrideBundleId"
    private let kTempOverrideExpiry = "tempOverrideExpiry"
    
    public var onStateChanged: (() -> Void)?
    
    private override init() {
        super.init()
        registerDefaults()
        setupAppActivationObserver()
        setupTimer()
    }
    
    private func registerDefaults() {
        let defaultValues: [String: Any] = [
            kRoutingMode: RoutingMode.lastActive.rawValue,
            kWorkStartHour: 9,
            kWorkStartMinute: 0,
            kWorkEndHour: 18,
            kWorkEndMinute: 0,
            kWorkDays: [2, 3, 4, 5, 6] // Mon-Fri
        ]
        defaults.register(defaults: defaultValues)
        
        // Auto-detect initial work & personal browsers if not set
        if defaults.string(forKey: kWorkBundleId) == nil || defaults.string(forKey: kPersonalBundleId) == nil {
            autoConfigureInitialBrowsers()
        }
    }
    
    private func autoConfigureInitialBrowsers() {
        let browsers = availableBrowsers()
        guard !browsers.isEmpty else { return }
        
        // Prefer Brave for work and Zen for personal if present, or Chrome / Safari
        let bundleIds = browsers.map { $0.bundleId }
        
        var selectedWork: String?
        var selectedPersonal: String?
        
        if bundleIds.contains("com.brave.Browser") {
            selectedWork = "com.brave.Browser"
        } else if bundleIds.contains("com.google.Chrome") {
            selectedWork = "com.google.Chrome"
        }
        
        if bundleIds.contains("app.zen-browser.zen") {
            selectedPersonal = "app.zen-browser.zen"
        } else if bundleIds.contains("org.mozilla.firefox") {
            selectedPersonal = "org.mozilla.firefox"
        } else if bundleIds.contains("com.apple.Safari") {
            selectedPersonal = "com.apple.Safari"
        }
        
        if selectedWork == nil {
            selectedWork = browsers.first?.bundleId
        }
        if selectedPersonal == nil {
            selectedPersonal = browsers.first(where: { $0.bundleId != selectedWork })?.bundleId ?? selectedWork
        }
        
        if defaults.string(forKey: kWorkBundleId) == nil, let w = selectedWork {
            defaults.set(w, forKey: kWorkBundleId)
        }
        if defaults.string(forKey: kPersonalBundleId) == nil, let p = selectedPersonal {
            defaults.set(p, forKey: kPersonalBundleId)
        }
    }
    
    // MARK: - Browser Discovery
    
    public func availableBrowsers() -> [BrowserInfo] {
        var results: [BrowserInfo] = []
        var seenBundleIds = Set<String>()
        
        // 1. Applications registered for http scheme
        let excludedBundleIds: Set<String> = [
            "net.kovidgoyal.kitty",
            "com.googlecode.iterm2",
            "com.apple.Terminal",
            "org.hammerspoon.Hammerspoon",
            "org.freedownloadmanager.fdm",
            "ch.sudo.cyberduck",
            "com.alacritty",
            "com.sublimetext.4"
        ]
        
        if let dummyURL = URL(string: "http://example.com"),
           let appURLs = LSCopyApplicationURLsForURL(dummyURL as CFURL, .viewer)?.takeRetainedValue() as? [URL] {
            for appURL in appURLs {
                if let bundle = Bundle(url: appURL),
                   let bundleId = bundle.bundleIdentifier,
                   bundleId != Bundle.main.bundleIdentifier,
                   !excludedBundleIds.contains(bundleId),
                   !seenBundleIds.contains(bundleId) {
                    let name = (bundle.infoDictionary?["CFBundleDisplayName"] as? String)
                        ?? (bundle.infoDictionary?["CFBundleName"] as? String)
                        ?? appURL.deletingPathExtension().lastPathComponent
                    results.append(BrowserInfo(name: name, bundleId: bundleId, url: appURL))
                    seenBundleIds.insert(bundleId)
                }
            }
        }
        
        // 2. Also check common browser locations to guarantee detection
        let commonPaths = [
            "/Applications/Brave Browser.app",
            "/Applications/Zen.app",
            "/Applications/Google Chrome.app",
            "/Applications/Safari.app",
            "/Applications/Firefox.app",
            "/Applications/Arc.app",
            "/Applications/Microsoft Edge.app",
            "/Applications/Vivaldi.app",
            "/Applications/Orion.app"
        ]
        
        for path in commonPaths {
            let appURL = URL(fileURLWithPath: path)
            if FileManager.default.fileExists(atPath: path),
               let bundle = Bundle(url: appURL),
               let bundleId = bundle.bundleIdentifier,
               !seenBundleIds.contains(bundleId) {
                let name = (bundle.infoDictionary?["CFBundleDisplayName"] as? String)
                    ?? (bundle.infoDictionary?["CFBundleName"] as? String)
                    ?? appURL.deletingPathExtension().lastPathComponent
                results.append(BrowserInfo(name: name, bundleId: bundleId, url: appURL))
                seenBundleIds.insert(bundleId)
            }
        }
        
        return results.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    
    public func browser(for bundleId: String?) -> BrowserInfo? {
        guard let bundleId = bundleId else { return nil }
        return availableBrowsers().first(where: { $0.bundleId == bundleId })
    }
    
    // MARK: - Properties
    
    public var workBrowserBundleId: String {
        get { defaults.string(forKey: kWorkBundleId) ?? "com.brave.Browser" }
        set {
            defaults.set(newValue, forKey: kWorkBundleId)
            notifyChange()
        }
    }
    
    public var personalBrowserBundleId: String {
        get { defaults.string(forKey: kPersonalBundleId) ?? "app.zen-browser.zen" }
        set {
            defaults.set(newValue, forKey: kPersonalBundleId)
            notifyChange()
        }
    }
    
    public var routingMode: RoutingMode {
        get {
            guard let raw = defaults.string(forKey: kRoutingMode),
                  let mode = RoutingMode(rawValue: raw) else {
                return .lastActive
            }
            return mode
        }
        set {
            defaults.set(newValue.rawValue, forKey: kRoutingMode)
            notifyChange()
        }
    }
    
    public var lastActiveBundleId: String? {
        get {
            guard let id = defaults.string(forKey: kLastActiveBundleId) else { return nil }
            // Only consider it valid if it is one of our two configured browsers
            if id == workBrowserBundleId || id == personalBrowserBundleId {
                return id
            }
            return nil
        }
        set {
            defaults.set(newValue, forKey: kLastActiveBundleId)
            notifyChange()
        }
    }
    
    // Schedule Properties
    public var workStartHour: Int {
        get { defaults.integer(forKey: kWorkStartHour) }
        set { defaults.set(newValue, forKey: kWorkStartHour); notifyChange() }
    }
    
    public var workStartMinute: Int {
        get { defaults.integer(forKey: kWorkStartMinute) }
        set { defaults.set(newValue, forKey: kWorkStartMinute); notifyChange() }
    }
    
    public var workEndHour: Int {
        get { defaults.integer(forKey: kWorkEndHour) }
        set { defaults.set(newValue, forKey: kWorkEndHour); notifyChange() }
    }
    
    public var workEndMinute: Int {
        get { defaults.integer(forKey: kWorkEndMinute) }
        set { defaults.set(newValue, forKey: kWorkEndMinute); notifyChange() }
    }
    
    public var workDays: [Int] {
        get { (defaults.array(forKey: kWorkDays) as? [Int]) ?? [2, 3, 4, 5, 6] }
        set { defaults.set(newValue, forKey: kWorkDays); notifyChange() }
    }
    
    // Temporary Override
    public var temporaryOverrideBundleId: String? {
        if let expiry = defaults.object(forKey: kTempOverrideExpiry) as? Date {
            if Date() < expiry {
                return defaults.string(forKey: kTempOverrideBundleId)
            } else {
                clearTemporaryOverride()
            }
        }
        return nil
    }
    
    public var temporaryOverrideExpiry: Date? {
        if let expiry = defaults.object(forKey: kTempOverrideExpiry) as? Date, Date() < expiry {
            return expiry
        }
        return nil
    }
    
    public func setTemporaryOverride(bundleId: String, durationMinutes: Int) {
        let expiry = Date().addingTimeInterval(TimeInterval(durationMinutes * 60))
        defaults.set(bundleId, forKey: kTempOverrideBundleId)
        defaults.set(expiry, forKey: kTempOverrideExpiry)
        notifyChange()
    }
    
    public func clearTemporaryOverride() {
        defaults.removeObject(forKey: kTempOverrideBundleId)
        defaults.removeObject(forKey: kTempOverrideExpiry)
        notifyChange()
    }
    
    private func notifyChange() {
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        onStateChanged?()
    }
    
    // MARK: - Observer for Active Applications
    
    private func setupAppActivationObserver() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleAppActivation(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
        
        // Also check currently frontmost app right now
        if let frontApp = NSWorkspace.shared.frontmostApplication,
           let bundleId = frontApp.bundleIdentifier {
            recordIfBrowser(bundleId: bundleId)
        }
    }
    
    @objc private func handleAppActivation(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              let bundleId = app.bundleIdentifier else {
            return
        }
        recordIfBrowser(bundleId: bundleId)
    }
    
    private func recordIfBrowser(bundleId: String) {
        // Ignore ourselves
        if bundleId == Bundle.main.bundleIdentifier { return }
        
        // STRICT: Only track the two designated browsers (e.g. Zen and Brave).
        // Terminal, IDEs, Slack, and other apps are deliberately ignored so they don't hijack the last-used browser.
        guard bundleId == workBrowserBundleId || bundleId == personalBrowserBundleId else {
            return
        }
        
        if lastActiveBundleId != bundleId {
            logDB("Active browser switched to: \(bundleId)")
            lastActiveBundleId = bundleId
        }
    }
    
    private func setupTimer() {
        // Periodic check every 30s to update menu bar if temporary override expires or time boundary crossed
        Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
            self?.notifyChange()
        }
    }
    
    // MARK: - Routing Logic
    
    public var isWorkHoursNow: Bool {
        let calendar = Calendar.current
        let now = Date()
        let weekday = calendar.component(.weekday, from: now)
        guard workDays.contains(weekday) else { return false }
        
        let hour = calendar.component(.hour, from: now)
        let minute = calendar.component(.minute, from: now)
        let nowMinutes = hour * 60 + minute
        
        let startMinutes = workStartHour * 60 + workStartMinute
        let endMinutes = workEndHour * 60 + workEndMinute
        
        return nowMinutes >= startMinutes && nowMinutes < endMinutes
    }
    
    /// Returns the target browser bundle ID based on current rules and state
    public func targetBrowserBundleId() -> String {
        // 1. Temporary override takes highest priority
        if let tempId = temporaryOverrideBundleId {
            return tempId
        }
        
        // 2. Routing mode evaluation
        switch routingMode {
        case .work:
            return workBrowserBundleId
            
        case .personal:
            return personalBrowserBundleId
            
        case .timeBased:
            return isWorkHoursNow ? workBrowserBundleId : personalBrowserBundleId
            
        case .lastActive:
            // Use last active browser if known
            if let last = lastActiveBundleId, !last.isEmpty {
                return last
            }
            // Fallback: Check if either work or personal is currently running
            let running = NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier }
            if running.contains(personalBrowserBundleId) && !running.contains(workBrowserBundleId) {
                return personalBrowserBundleId
            }
            return workBrowserBundleId
        }
    }
    
    public func targetBrowserInfo() -> BrowserInfo? {
        let bundleId = targetBrowserBundleId()
        return browser(for: bundleId)
    }
    
    // MARK: - URL Handling
    
    public func openURL(_ url: URL) {
        logDB("Received openURL: \(url.absoluteString)")
        // Handle internal command scheme: dualbrowser://
        if url.scheme?.lowercased() == "dualbrowser" {
            handleInternalCommand(url: url)
            return
        }
        
        let targetId = targetBrowserBundleId()
        logDB("Routing \(url.absoluteString) to: \(targetId)")
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: targetId) else {
            // Fallback to default system open
            logDB("Could not find application for \(targetId), falling back to NSWorkspace.shared.open")
            NSWorkspace.shared.open(url)
            return
        }
        
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        
        NSWorkspace.shared.open([url], withApplicationAt: appURL, configuration: config) { app, error in
            if let error = error {
                logDB("DualBrowser error opening URL \(url) with \(targetId): \(error.localizedDescription)")
                NSWorkspace.shared.open(url)
            } else {
                logDB("Successfully opened in: \(app?.localizedName ?? targetId)")
            }
        }
    }
    
    private func handleInternalCommand(url: URL) {
        // e.g. dualbrowser://toggle -> toggle work / personal
        // dualbrowser://override?mode=personal&minutes=60
        // dualbrowser://set?mode=auto
        guard let host = url.host?.lowercased() else { return }
        
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let queryItems = components?.queryItems ?? []
        
        switch host {
        case "toggle":
            // Toggle between work and personal
            let current = targetBrowserBundleId()
            if current == workBrowserBundleId {
                setTemporaryOverride(bundleId: personalBrowserBundleId, durationMinutes: 60)
            } else {
                setTemporaryOverride(bundleId: workBrowserBundleId, durationMinutes: 60)
            }
            
        case "override":
            let mode = queryItems.first(where: { $0.name == "browser" })?.value
            let minutes = Int(queryItems.first(where: { $0.name == "minutes" })?.value ?? "60") ?? 60
            if mode == "work" {
                setTemporaryOverride(bundleId: workBrowserBundleId, durationMinutes: minutes)
            } else if mode == "personal" {
                setTemporaryOverride(bundleId: personalBrowserBundleId, durationMinutes: minutes)
            } else if mode == "clear" {
                clearTemporaryOverride()
            }
            
        case "set":
            if let modeStr = queryItems.first(where: { $0.name == "mode" })?.value,
               let newMode = RoutingMode(rawValue: modeStr) {
                clearTemporaryOverride()
                routingMode = newMode
            }
            
        default:
            break
        }
    }
}
