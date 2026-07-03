import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBarController: StatusBarController?
    private let serviceProvider = ServiceProvider()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NSApp.servicesProvider = serviceProvider
        NSUpdateDynamicServices()
        statusBarController = StatusBarController()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        CleanCoordinator.shared.cleanFiles(urls)
    }
}

// AppDelegate wires the app together on launch. setActivationPolicy(.accessory)
// makes RMD a menu bar only agent with no Dock icon, matching the lightweight
// design. It registers the ServiceProvider so the Finder "Remove metadata"
// service reaches our handler, calls NSUpdateDynamicServices so the item is
// picked up promptly, and creates the StatusBarController that shows the "R".
// application(_:open:) lets files opened through the system (for example the
// open panel or a future drop on a Dock icon) flow into the same coordinator.
