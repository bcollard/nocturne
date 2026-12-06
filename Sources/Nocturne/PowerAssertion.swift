import Foundation
import IOKit.pwr_mgt

/// The IOKit assertion types Nocturne uses. The C headers define these with
/// `CFSTR(...)`, which Swift does not import, so the literal names are spelled
/// out here. They are the strings `pmset -g assertions` prints.
enum AssertionKind: String, CaseIterable {
    /// Stops idle sleep of the system. The display may still dim and sleep.
    case preventSystemSleep = "PreventUserIdleSystemSleep"
    /// Stops idle sleep of the display, which also keeps the system awake.
    case preventDisplaySleep = "PreventUserIdleDisplaySleep"
}

/// Creates and releases power assertions. A protocol so tests can count calls
/// without touching the real power manager.
protocol AssertionBackend: AnyObject {
    /// Returns an assertion ID, or nil if the power manager refused.
    func create(_ kind: AssertionKind, reason: String) -> UInt32?
    func release(_ id: UInt32)
}

/// The real backend: `IOPMAssertionCreateWithName` / `IOPMAssertionRelease`.
///
/// This is the same API `caffeinate` uses. The kernel drops an assertion when
/// the process that owns it exits, so a crash or force-quit cannot leave the
/// Mac stuck awake.
final class IOKitAssertionBackend: AssertionBackend {
    func create(_ kind: AssertionKind, reason: String) -> UInt32? {
        var id = IOPMAssertionID(0)
        let result = IOPMAssertionCreateWithName(
            kind.rawValue as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &id
        )
        return result == kIOReturnSuccess ? id : nil
    }

    func release(_ id: UInt32) {
        IOPMAssertionRelease(id)
    }
}
