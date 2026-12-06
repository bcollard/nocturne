import Foundation
import ServiceManagement

/// User preferences. Few enough that they live as checkmarks in the menu
/// rather than in a Settings window.
@MainActor
final class Settings {
    static let shared = Settings()

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.playsStartSound: true,
            Key.playsEndSound: true,
            Key.lowBatteryThreshold: 0,
        ])
    }

    private enum Key {
        static let keepsDisplayAwake = "keepsDisplayAwake"
        static let activatesAtLaunch = "activatesAtLaunch"
        static let keepsAwakeWithLidClosed = "keepsAwakeWithLidClosed"
        static let showsTimeInMenuBar = "showsTimeInMenuBar"
        static let playsStartSound = "playsStartSound"
        static let playsEndSound = "playsEndSound"
        static let lowBatteryThreshold = "lowBatteryThreshold"
    }

    /// Disable lid-close sleep while a session runs (through the root helper).
    var keepsAwakeWithLidClosed: Bool {
        get { defaults.bool(forKey: Key.keepsAwakeWithLidClosed) }
        set { defaults.set(newValue, forKey: Key.keepsAwakeWithLidClosed) }
    }

    /// Show the remaining time of a timed session next to the icon.
    var showsTimeInMenuBar: Bool {
        get { defaults.bool(forKey: Key.showsTimeInMenuBar) }
        set { defaults.set(newValue, forKey: Key.showsTimeInMenuBar) }
    }

    var playsStartSound: Bool {
        get { defaults.bool(forKey: Key.playsStartSound) }
        set { defaults.set(newValue, forKey: Key.playsStartSound) }
    }

    var playsEndSound: Bool {
        get { defaults.bool(forKey: Key.playsEndSound) }
        set { defaults.set(newValue, forKey: Key.playsEndSound) }
    }

    /// End the session on battery at or under this percentage. 0 = off.
    var lowBatteryThreshold: Int {
        get { defaults.integer(forKey: Key.lowBatteryThreshold) }
        set { defaults.set(newValue, forKey: Key.lowBatteryThreshold) }
    }

    /// Hold a display assertion as well as the system one.
    var keepsDisplayAwake: Bool {
        get { defaults.bool(forKey: Key.keepsDisplayAwake) }
        set { defaults.set(newValue, forKey: Key.keepsDisplayAwake) }
    }

    /// Start an indefinite session as soon as the app launches.
    var activatesAtLaunch: Bool {
        get { defaults.bool(forKey: Key.activatesAtLaunch) }
        set { defaults.set(newValue, forKey: Key.activatesAtLaunch) }
    }

    /// Backed by the system login-item list, not by UserDefaults, so it stays
    /// correct when the user removes Nocturne in System Settings.
    var launchesAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                NSLog("Nocturne: could not change the login item: \(error.localizedDescription)")
            }
        }
    }
}
