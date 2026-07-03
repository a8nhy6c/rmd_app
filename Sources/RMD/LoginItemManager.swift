import Foundation
import ServiceManagement

final class LoginItemManager {
    static let shared = LoginItemManager()

    var isSupported: Bool {
        if #available(macOS 13.0, *) { return true }
        return false
    }

    var isEnabled: Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return false
    }

    @discardableResult
    func setEnabled(_ shouldEnable: Bool) -> Bool {
        guard #available(macOS 13.0, *) else { return false }
        do {
            if shouldEnable {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return true
        } catch {
            NSLog("RMD login item change failed: \(error)")
            return false
        }
    }
}

// LoginItemManager controls whether RMD starts automatically when the user logs
// in to their Mac, which is what keeps the persistent menu bar "R" available
// after a restart. It uses SMAppService, the modern ServiceManagement API, so no
// separate helper bundle is needed: the main app registers itself. This is a
// start at login toggle only, not an account of any kind, and it triggers no
// network activity. On macOS 12 (below SMAppService) the toggle reports
// unsupported and the menu shows it disabled.
