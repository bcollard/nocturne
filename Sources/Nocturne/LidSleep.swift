import AppKit
import NocturneShared
import ServiceManagement

/// Talks to the root helper that runs `pmset disablesleep`.
///
/// The helper is a launchd daemon inside the app bundle, registered with
/// SMAppService. macOS asks the user to approve it once in System Settings >
/// General > Login Items. The XPC connection stays open while lid sleep is
/// disabled: if Nocturne quits or crashes, the connection drops and the helper
/// restores normal sleep on its own.
@MainActor
final class LidSleepController {
    private let service = SMAppService.daemon(plistName: HelperIdentity.plistName)
    private var connection: NSXPCConnection?
    /// What the app last asked for, to replay after a helper restart.
    private(set) var isDisabled = false

    enum Readiness {
        case ready
        case needsApproval
        case failed(String)
    }

    var isApproved: Bool { service.status == .enabled }

    /// Registers the helper if needed. Opens System Settings when macOS waits
    /// for the user's approval.
    func prepare() -> Readiness {
        switch service.status {
        case .enabled:
            return .ready
        case .requiresApproval:
            SMAppService.openSystemSettingsLoginItems()
            return .needsApproval
        case .notRegistered, .notFound:
            do {
                try service.register()
            } catch {
                if service.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                    return .needsApproval
                }
                NSLog("Nocturne: helper registration failed: \(error) status=\(service.status.rawValue)")
                return .failed(error.localizedDescription)
            }
            if service.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
                return .needsApproval
            }
            return service.status == .enabled ? .ready : .failed("Helper status: \(service.status.rawValue)")
        @unknown default:
            return .failed("Unknown helper status")
        }
    }

    /// Removes the helper from launchd. Restores sleep first.
    func uninstall() {
        set(false)
        connection?.invalidate()
        connection = nil
        try? service.unregister()
    }

    func set(_ disabled: Bool, completion: ((Bool) -> Void)? = nil) {
        guard isApproved else {
            completion?(false)
            return
        }
        guard disabled != isDisabled || completion != nil else { return }
        isDisabled = disabled
        let proxy = ensureConnection().remoteObjectProxyWithErrorHandler { error in
            NSLog("Nocturne: helper call failed: \(error.localizedDescription)")
            DispatchQueue.main.async { completion?(false) }
        } as? LidSleepControl
        proxy?.setLidSleepDisabled(disabled) { ok in
            DispatchQueue.main.async { completion?(ok) }
        }
        if !disabled {
            // Nothing to hold: drop the connection so the helper can idle.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                guard let self, !self.isDisabled else { return }
                self.connection?.invalidate()
                self.connection = nil
            }
        }
    }

    private func ensureConnection() -> NSXPCConnection {
        if let connection { return connection }
        let connection = NSXPCConnection(machServiceName: HelperIdentity.machService, options: .privileged)
        connection.remoteObjectInterface = NSXPCInterface(with: LidSleepControl.self)
        connection.setCodeSigningRequirement(CodeSigning.requirement(forPeer: HelperIdentity.helperIdentifier))
        connection.interruptionHandler = { [weak self] in
            // The helper restarted and released our hold; ask again.
            DispatchQueue.main.async {
                guard let self, self.isDisabled else { return }
                self.isDisabled = false
                self.set(true)
            }
        }
        connection.invalidationHandler = { [weak self] in
            DispatchQueue.main.async { self?.connection = nil }
        }
        connection.resume()
        self.connection = connection
        return connection
    }
}
