import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = Settings.shared
    private lazy var session = Session(keepsDisplayAwake: settings.keepsDisplayAwake)
    private let lidSleep = LidSleepController()
    private var statusItem: NSStatusItem?
    /// Runs only while a session is active: refreshes the menu bar time and
    /// checks the battery.
    private var heartbeat: Timer?

    /// Durations offered in the "Stay Awake For" submenu.
    static let presets: [(title: String, seconds: TimeInterval)] = [
        ("15 Minutes", 15 * 60),
        ("30 Minutes", 30 * 60),
        ("1 Hour", 60 * 60),
        ("2 Hours", 2 * 60 * 60),
        ("4 Hours", 4 * 60 * 60),
        ("8 Hours", 8 * 60 * 60),
    ]

    /// Choices for "End on Low Battery". 0 = off.
    static let batteryThresholds = [0, 10, 20, 30, 50]

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        item.button?.imagePosition = .imageLeading
        statusItem = item

        session.onChange = { [weak self] in self?.sessionChanged() }
        session.onStart = { [weak self] in
            guard let self else { return }
            if self.settings.playsStartSound { Sounds.play(Sounds.start) }
        }
        session.onEnd = { [weak self] _ in
            guard let self else { return }
            if self.settings.playsEndSound { Sounds.play(Sounds.end) }
        }
        updateStatusItem()

        if settings.activatesAtLaunch {
            session.start(.indefinite)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        // The kernel releases assertions on exit and the helper restores lid
        // sleep when the connection drops; this just does it in order.
        session.stop()
        lidSleep.set(false)
    }

    // MARK: Session side effects

    private func sessionChanged() {
        applyLidSleep()
        if session.isActive {
            if heartbeat == nil {
                let timer = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.beat() }
                }
                timer.tolerance = 5
                RunLoop.main.add(timer, forMode: .common)
                heartbeat = timer
            }
            beat()
        } else {
            heartbeat?.invalidate()
            heartbeat = nil
        }
        updateStatusItem()
    }

    private func beat() {
        session.tick()
        if session.isActive, Battery.shouldEndSession(Battery.read(), threshold: settings.lowBatteryThreshold) {
            session.stop(reason: .lowBattery)
        }
        updateStatusItem()
    }

    /// Lid sleep is disabled only while a session runs and the option is on.
    private func applyLidSleep() {
        lidSleep.set(session.isActive && settings.keepsAwakeWithLidClosed)
    }

    // MARK: Status item

    private func updateStatusItem() {
        let name = session.isActive ? "moon.stars.fill" : "moon.zzz"
        let description = session.isActive ? "Nocturne: keeping the Mac awake" : "Nocturne: sleep allowed"
        let image = NSImage(systemSymbolName: name, accessibilityDescription: description)
        image?.isTemplate = true
        statusItem?.button?.image = image
        statusItem?.button?.toolTip = description

        if settings.showsTimeInMenuBar, let remaining = session.remaining {
            statusItem?.button?.title = " " + Self.compact(remaining)
        } else {
            statusItem?.button?.title = ""
        }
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
        let lid = toggle("Keep Awake with Lid Closed", settings.keepsAwakeWithLidClosed, #selector(toggleLidClosed))
        lid.toolTip = "Runs pmset disablesleep through a helper you approve once in System Settings. Mind the heat if the Mac is in a bag."
        menu.addItem(lid)

        let settingsItem = NSMenuItem(title: "Settings", action: nil, keyEquivalent: "")
        settingsItem.submenu = settingsMenu()
        menu.addItem(settingsItem)

        menu.addItem(.separator())
        menu.addItem(item("About Nocturne", #selector(showAbout)))
        menu.addItem(item("Quit Nocturne", #selector(quit), key: "q"))
    }

    private func settingsMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(toggle("Show Time in Menu Bar", settings.showsTimeInMenuBar, #selector(toggleShowTime)))
        menu.addItem(toggle("Sound When a Session Starts", settings.playsStartSound, #selector(toggleStartSound)))
        menu.addItem(toggle("Sound When a Session Ends", settings.playsEndSound, #selector(toggleEndSound)))

        let battery = NSMenuItem(title: "End on Low Battery", action: nil, keyEquivalent: "")
        let batteryMenu = NSMenu()
        for threshold in Self.batteryThresholds {
            let entry = toggle(threshold == 0 ? "Never" : "At \(threshold)%",
                               settings.lowBatteryThreshold == threshold,
                               #selector(setBatteryThreshold(_:)))
            entry.tag = threshold
            batteryMenu.addItem(entry)
        }
        battery.submenu = batteryMenu
        menu.addItem(battery)

        menu.addItem(.separator())
        menu.addItem(toggle("Stay Awake at Launch", settings.activatesAtLaunch, #selector(toggleActivateAtLaunch)))
        menu.addItem(toggle("Open at Login", settings.launchesAtLogin, #selector(toggleLogin)))
        if lidSleep.isApproved {
            menu.addItem(.separator())
            menu.addItem(item("Remove Lid-Closed Helper", #selector(removeHelper)))
        }
        return menu
    }

    private func statusLine() -> String {
        guard session.isActive else { return "Sleep allowed" }
        let lid = settings.keepsAwakeWithLidClosed && lidSleep.isApproved ? ", lid closed too" : ""
        guard let remaining = session.remaining else { return "Awake until you stop it\(lid)" }
        return "Awake for \(Self.format(remaining)) more\(lid)"
    }

    /// "1 h 05 min", "42 min", "under 1 min".
    static func format(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded(.up))
        if minutes < 1 { return "under 1 min" }
        if minutes < 60 { return "\(minutes) min" }
        return String(format: "%d h %02d min", minutes / 60, minutes % 60)
    }

    /// Menu bar form: "42m", "1:05".
    static func compact(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded(.up)))
        if minutes < 60 { return "\(minutes)m" }
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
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

    @objc private func toggleLidClosed() {
        if settings.keepsAwakeWithLidClosed {
            settings.keepsAwakeWithLidClosed = false
            applyLidSleep()
            return
        }
        switch lidSleep.prepare() {
        case .ready:
            settings.keepsAwakeWithLidClosed = true
            applyLidSleep()
        case .needsApproval:
            // Remember the choice; it takes effect once the helper is approved.
            settings.keepsAwakeWithLidClosed = true
            alert("Approve the Nocturne helper",
                  "macOS needs your approval to run the helper that keeps the Mac awake with the lid closed. In System Settings > General > Login Items & Extensions, turn on Nocturne under \"Allow in the Background\", then start a session again.")
        case .failed(let message):
            alert("Could not install the helper", message)
        }
    }

    @objc private func removeHelper() {
        settings.keepsAwakeWithLidClosed = false
        lidSleep.uninstall()
    }

    @objc private func toggleShowTime() {
        settings.showsTimeInMenuBar.toggle()
        updateStatusItem()
    }

    @objc private func toggleStartSound() {
        settings.playsStartSound.toggle()
        if settings.playsStartSound { Sounds.play(Sounds.start) }
    }

    @objc private func toggleEndSound() {
        settings.playsEndSound.toggle()
        if settings.playsEndSound { Sounds.play(Sounds.end) }
    }

    @objc private func setBatteryThreshold(_ sender: NSMenuItem) {
        settings.lowBatteryThreshold = sender.tag
        if session.isActive { beat() }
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

    private func alert(_ title: String, _ message: String) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.runModal()
    }
}
