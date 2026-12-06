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
    }

    private enum Key {
        static let keepsDisplayAwake = "keepsDisplayAwake"
        static let activatesAtLaunch = "activatesAtLaunch"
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
