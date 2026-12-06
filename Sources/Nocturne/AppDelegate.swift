import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = Settings.shared
    private lazy var session = Session(keepsDisplayAwake: settings.keepsDisplayAwake)
    private var statusItem: NSStatusItem?

    /// Durations offered in the "Stay Awake For" submenu.
    static let presets: [(title: String, seconds: TimeInterval)] = [
        ("15 Minutes", 15 * 60),
        ("30 Minutes", 30 * 60),
        ("1 Hour", 60 * 60),
        ("2 Hours", 2 * 60 * 60),
        ("4 Hours", 4 * 60 * 60),
        ("8 Hours", 8 * 60 * 60),
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        statusItem = item

        session.onChange = { [weak self] in self?.updateIcon() }
        updateIcon()

        if settings.activatesAtLaunch {
            session.start(.indefinite)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        // The kernel releases assertions on exit anyway; this keeps the log clean.
        session.stop()
    }

    // MARK: Status item

    private func updateIcon() {
        let name = session.isActive ? "moon.stars.fill" : "moon.zzz"
        let description = session.isActive ? "Nocturne: keeping the Mac awake" : "Nocturne: sleep allowed"
        let image = NSImage(systemSymbolName: name, accessibilityDescription: description)
        image?.isTemplate = true
        statusItem?.button?.image = image
        statusItem?.button?.toolTip = description
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        session.tick()
        menu.removeAllItems()

        let status = NSMenuItem(title: statusLine(), action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        menu.addItem(.separator())

        if session.isActive {
            menu.addItem(item("Allow Sleep", #selector(stop), key: "s"))
        } else {
            menu.addItem(item("Stay Awake", #selector(startIndefinite), key: "s"))
        }

        let forItem = NSMenuItem(title: "Stay Awake For", action: nil, keyEquivalent: "")
        let forMenu = NSMenu()
        for (index, preset) in Self.presets.enumerated() {
            let entry = item(preset.title, #selector(startPreset(_:)))
            entry.tag = index
            forMenu.addItem(entry)
        }
        forItem.submenu = forMenu
        menu.addItem(forItem)

        menu.addItem(.separator())
        menu.addItem(toggle("Keep Display On", settings.keepsDisplayAwake, #selector(toggleDisplay)))
        menu.addItem(toggle("Stay Awake at Launch", settings.activatesAtLaunch, #selector(toggleActivateAtLaunch)))
        menu.addItem(toggle("Open at Login", settings.launchesAtLogin, #selector(toggleLogin)))

        menu.addItem(.separator())
        let about = item("About Nocturne", #selector(showAbout))
        menu.addItem(about)
        menu.addItem(item("Quit Nocturne", #selector(quit), key: "q"))
    }

    private func statusLine() -> String {
        guard session.isActive else { return "Sleep allowed" }
        guard let remaining = session.remaining else { return "Awake until you stop it" }
        return "Awake for \(Self.format(remaining)) more"
    }

    /// "1 h 05 min", "42 min", "under 1 min".
    static func format(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded(.up))
        if minutes < 1 { return "under 1 min" }
        if minutes < 60 { return "\(minutes) min" }
        return String(format: "%d h %02d min", minutes / 60, minutes % 60)
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    private func toggle(_ title: String, _ on: Bool, _ action: Selector) -> NSMenuItem {
        let item = item(title, action)
        item.state = on ? .on : .off
        return item
    }

    // MARK: Actions

    @objc private func startIndefinite() {
        session.start(.indefinite)
    }

    @objc private func startPreset(_ sender: NSMenuItem) {
        session.start(.seconds(Self.presets[sender.tag].seconds))
    }

    @objc private func stop() {
        session.stop()
    }

    @objc private func toggleDisplay() {
        settings.keepsDisplayAwake.toggle()
        session.keepsDisplayAwake = settings.keepsDisplayAwake
    }

    @objc private func toggleActivateAtLaunch() {
        settings.activatesAtLaunch.toggle()
    }

    @objc private func toggleLogin() {
        settings.launchesAtLogin.toggle()
    }

    @objc private func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
