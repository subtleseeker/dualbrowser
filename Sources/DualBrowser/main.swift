import Foundation
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController?
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Register for Apple Events (kAEGetURL) to receive incoming URLs from macOS
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleGetURLEvent(_:withReplyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
        
        // Initialize status bar item
        menuBarController = MenuBarController()
        
        // Check command line arguments
        handleCommandLineArguments()
    }
    
    @objc func handleGetURLEvent(_ event: NSAppleEventDescriptor, withReplyEvent replyEvent: NSAppleEventDescriptor) {
        guard let urlString = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let url = URL(string: urlString) else {
            return
        }
        BrowserManager.shared.openURL(url)
    }
    
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            BrowserManager.shared.openURL(url)
        }
    }
    
    private func handleCommandLineArguments() {
        let args = CommandLine.arguments
        guard args.count > 1 else { return }
        
        for arg in args.dropFirst() {
            if arg == "--toggle" || arg == "-t" {
                let current = BrowserManager.shared.targetBrowserBundleId()
                if current == BrowserManager.shared.workBrowserBundleId {
                    BrowserManager.shared.setTemporaryOverride(bundleId: BrowserManager.shared.personalBrowserBundleId, durationMinutes: 60)
                } else {
                    BrowserManager.shared.setTemporaryOverride(bundleId: BrowserManager.shared.workBrowserBundleId, durationMinutes: 60)
                }
            } else if arg == "--work" || arg == "-w" {
                BrowserManager.shared.clearTemporaryOverride()
                BrowserManager.shared.routingMode = .work
            } else if arg == "--personal" || arg == "-p" {
                BrowserManager.shared.clearTemporaryOverride()
                BrowserManager.shared.routingMode = .personal
            } else if arg == "--auto" || arg == "-a" {
                BrowserManager.shared.clearTemporaryOverride()
                BrowserManager.shared.routingMode = .lastActive
            } else if arg.starts(with: "http://") || arg.starts(with: "https://") || arg.starts(with: "dualbrowser://") {
                if let url = URL(string: arg) {
                    BrowserManager.shared.openURL(url)
                }
            }
        }
    }
}

// Entry Point
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
