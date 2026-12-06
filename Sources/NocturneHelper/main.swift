import Foundation
import NocturneShared

// Root helper for "Keep Awake with Lid Closed".
//
// Power assertions cannot stop the sleep that closing the lid triggers; only
// `pmset disablesleep 1` can, and it needs root. This daemon runs that one
// command for the app and nothing else.
//
// Fail-safe: `disablesleep` persists across reboots, so a crashed app must not
// leave it on. The helper keeps it on only while the connection that asked for
// it is alive, and a marker file lets it undo a leftover setting at boot
// (RunAtLoad) if the helper itself was killed.

let markerDirectory = URL(fileURLWithPath: "/Library/Application Support/io.github.bcollard.Nocturne")
let marker = markerDirectory.appendingPathComponent("lid-sleep-disabled")

@discardableResult
func pmset(disableSleep: Bool) -> Bool {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
    process.arguments = ["-a", "disablesleep", disableSleep ? "1" : "0"]
    do {
        try process.run()
        process.waitUntilExit()
    } catch {
        NSLog("NocturneHelper: pmset failed to start: \(error.localizedDescription)")
        return false
    }
    let ok = process.terminationStatus == 0
    if ok {
        if disableSleep {
            try? FileManager.default.createDirectory(at: markerDirectory, withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: marker.path, contents: Data())
        } else {
            try? FileManager.default.removeItem(at: marker)
        }
    }
    NSLog("NocturneHelper: disablesleep \(disableSleep ? 1 : 0) -> \(ok ? "ok" : "exit \(process.terminationStatus)")")
    return ok
}

/// All state lives on this queue.
let queue = DispatchQueue(label: "io.github.bcollard.Nocturne.helper")
/// Connections that currently want lid sleep disabled.
var holders = Set<ObjectIdentifier>()

func update(_ id: ObjectIdentifier, wants disabled: Bool) -> Bool {
    let wasDisabled = !holders.isEmpty
    if disabled { holders.insert(id) } else { holders.remove(id) }
    let nowDisabled = !holders.isEmpty
    guard wasDisabled != nowDisabled else { return true }
    return pmset(disableSleep: nowDisabled)
}

final class Controller: NSObject, LidSleepControl {
    private let id: ObjectIdentifier
    init(id: ObjectIdentifier) { self.id = id }

    func setLidSleepDisabled(_ disabled: Bool, reply: @escaping (Bool) -> Void) {
        queue.async { reply(update(self.id, wants: disabled)) }
    }
}

final class ListenerDelegate: NSObject, NSXPCListenerDelegate {
    private let requirement = CodeSigning.requirement(forPeer: HelperIdentity.appIdentifier)

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        // Only Nocturne, signed by the same team as this helper, may connect.
        connection.setCodeSigningRequirement(requirement)
        let id = ObjectIdentifier(connection)
        connection.exportedInterface = NSXPCInterface(with: LidSleepControl.self)
        connection.exportedObject = Controller(id: id)
        let release = { queue.async { _ = update(id, wants: false) } }
        connection.invalidationHandler = release
        connection.interruptionHandler = release
        connection.resume()
        return true
    }
}

// Undo a setting left by a previous run that did not get to clean up.
if FileManager.default.fileExists(atPath: marker.path) {
    NSLog("NocturneHelper: found a leftover disablesleep marker, restoring normal sleep")
    pmset(disableSleep: false)
}

let delegate = ListenerDelegate()
let listener = NSXPCListener(machServiceName: HelperIdentity.machService)
listener.delegate = delegate
listener.resume()
RunLoop.main.run()
