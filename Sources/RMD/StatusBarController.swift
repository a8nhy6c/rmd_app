import AppKit

final class StatusBarController {
    private let statusItem: NSStatusItem
    private let statusItemView: StatusItemView
    private var blinkTimer: Timer?

    init() {
        statusItem = NSStatusBar.system.statusItem(withLength: 28)
        statusItemView = StatusItemView(frame: NSRect(x: 0, y: 0, width: 28, height: 22))

        if let button = statusItem.button {
            statusItemView.frame = button.bounds
            statusItemView.autoresizingMask = [.width, .height]
            button.addSubview(statusItemView)
        }

        statusItemView.onClick = { [weak self] in
            self?.showMenu()
        }
        statusItemView.onDropFiles = { droppedURLs in
            CleanCoordinator.shared.cleanFiles(droppedURLs)
        }

        HistoryStore.shared.onChange = { [weak self] in
            self?.rebuildMenuIfVisible()
        }
        CleanCoordinator.shared.onActivityChange = { [weak self] isActive in
            self?.setBlinking(isActive)
        }
    }

    private func showMenu() {
        let menu = buildMenu()
        statusItem.menu = menu
        statusItemView.onClickReleaseMenu(statusItem, menu)
    }

    private func rebuildMenuIfVisible() {
        if let menu = statusItem.menu {
            replaceMenuItems(menu)
        }
    }

    private func setBlinking(_ isActive: Bool) {
        statusItemView.isActive = isActive
        blinkTimer?.invalidate()
        blinkTimer = nil
        if isActive {
            statusItemView.blinkVisible = true
            blinkTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                self?.statusItemView.blinkVisible.toggle()
            }
        } else {
            statusItemView.blinkVisible = true
        }
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        replaceMenuItems(menu)
        return menu
    }

    private func replaceMenuItems(_ menu: NSMenu) {
        menu.removeAllItems()

        let header = NSMenuItem(title: "RMD - Remove Metadata", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(NSMenuItem.separator())

        let entries = HistoryStore.shared.entries
        if entries.isEmpty {
            let empty = NSMenuItem(title: "No files processed yet", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            for entry in entries.prefix(15) {
                let title = symbol(for: entry.state) + "  " + entry.fileName
                let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                item.toolTip = entry.detail
                item.isEnabled = false
                menu.addItem(item)
            }
        }

        menu.addItem(NSMenuItem.separator())

        let chooseItem = NSMenuItem(title: "Remove metadata from files...",
                                    action: #selector(chooseFiles), keyEquivalent: "o")
        chooseItem.target = self
        menu.addItem(chooseItem)

        let clearItem = NSMenuItem(title: "Clear history", action: #selector(clearHistory), keyEquivalent: "")
        clearItem.target = self
        menu.addItem(clearItem)

        menu.addItem(NSMenuItem.separator())

        let loginItem = NSMenuItem(title: "Start at login", action: #selector(toggleLoginItem), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = LoginItemManager.shared.isEnabled ? .on : .off
        loginItem.isEnabled = LoginItemManager.shared.isSupported
        menu.addItem(loginItem)

        let quitItem = NSMenuItem(title: "Quit RMD", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    private func symbol(for state: HistoryEntryState) -> String {
        switch state {
        case .queued: return "[Queue]"
        case .processing: return "[Working]"
        case .cleaned: return "[Done]"
        case .notFullyCleaned: return "[!]"
        case .failed: return "[X]"
        }
    }

    @objc private func chooseFiles() {
        let openPanel = NSOpenPanel()
        openPanel.canChooseFiles = true
        openPanel.canChooseDirectories = false
        openPanel.allowsMultipleSelection = true
        openPanel.allowedContentTypes = []
        openPanel.message = "Choose image, pdf, video or audio files to remove metadata from"
        NSApp.activate(ignoringOtherApps: true)
        if openPanel.runModal() == .OK {
            CleanCoordinator.shared.cleanFiles(openPanel.urls)
        }
    }

    @objc private func clearHistory() {
        HistoryStore.shared.clear()
    }

    @objc private func toggleLoginItem() {
        LoginItemManager.shared.setEnabled(!LoginItemManager.shared.isEnabled)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

extension StatusItemView {
    func onClickReleaseMenu(_ item: NSStatusItem, _ menu: NSMenu) {
        menu.popUp(positioning: nil,
                   at: NSPoint(x: 0, y: bounds.height + 4),
                   in: self)
        item.menu = nil
    }
}

// StatusBarController owns the menu bar item. It installs the StatusItemView
// that draws the "R" and accepts drops, and builds the click menu that shows the
// recent history plus actions to pick files, clear history, and quit.
//
// The menu is attached only for the duration of a click (popUp then detach) so
// that the StatusItemView keeps receiving mouse and drag events the rest of the
// time; if the menu stayed permanently assigned to the status item the view
// would stop getting clicks. Blinking is driven by a repeating timer that
// toggles blinkVisible while any clean batch is active, and stops when the
// coordinator reports the work is done.
