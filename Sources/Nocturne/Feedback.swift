import AppKit
import IOKit.ps

/// Short system sounds for session start and end.
enum Sounds {
    static let start = "Pop"
    static let end = "Glass"

    static func play(_ name: String) {
        NSSound(named: NSSound.Name(name))?.play()
    }
}

/// Reads the internal battery through IOKit's power-source API.
enum Battery {
    struct Reading: Equatable {
        var percent: Int
        var onBattery: Bool
    }

    /// Nil on a Mac without a battery.
    static func read() -> Reading? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in list {
            guard let info = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any],
                  info[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = info[kIOPSCurrentCapacityKey] as? Int,
                  let max = info[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
            let state = info[kIOPSPowerSourceStateKey] as? String
            return Reading(percent: current * 100 / max, onBattery: state == kIOPSBatteryPowerValue)
        }
        return nil
    }

    /// True when a session should end: running on battery at or under the
    /// threshold. A threshold of 0 means the feature is off.
    static func shouldEndSession(_ reading: Reading?, threshold: Int) -> Bool {
        guard threshold > 0, let reading, reading.onBattery else { return false }
        return reading.percent <= threshold
    }
}
