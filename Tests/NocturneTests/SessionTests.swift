import XCTest
@testable import Nocturne

/// Records calls instead of talking to the power manager.
final class FakeBackend: AssertionBackend {
    var nextID: UInt32 = 1
    var held: [UInt32: AssertionKind] = [:]
    var refuse = false

    func create(_ kind: AssertionKind, reason: String) -> UInt32? {
        guard !refuse else { return nil }
        defer { nextID += 1 }
        held[nextID] = kind
        return nextID
    }

    func release(_ id: UInt32) {
        held[id] = nil
    }

    var kinds: Set<AssertionKind> { Set(held.values) }
}

@MainActor
final class SessionTests: XCTestCase {
    private var backend: FakeBackend!
    private var clock: Date!

    override func setUp() async throws {
        backend = FakeBackend()
        clock = Date(timeIntervalSince1970: 1_000_000)
    }

    private func makeSession(display: Bool = false) -> Session {
        Session(backend: backend, keepsDisplayAwake: display, now: { [unowned self] in self.clock }, scheduleTimers: false)
    }

    func testIndefiniteHoldsSystemAssertionOnly() {
        let session = makeSession()
        session.start(.indefinite)
        XCTAssertTrue(session.isActive)
        XCTAssertNil(session.remaining)
        XCTAssertEqual(backend.kinds, [.preventSystemSleep])
    }

    func testDisplayOptionAddsDisplayAssertion() {
        let session = makeSession(display: true)
        session.start(.indefinite)
        XCTAssertEqual(backend.kinds, [.preventSystemSleep, .preventDisplaySleep])
    }

    func testStopReleasesEverything() {
        let session = makeSession(display: true)
        session.start(.indefinite)
        session.stop()
        XCTAssertFalse(session.isActive)
        XCTAssertTrue(backend.held.isEmpty)
    }

    func testTimedSessionExpires() {
        let session = makeSession()
        session.start(.seconds(600))
        XCTAssertEqual(session.remaining, 600)

        clock = clock.addingTimeInterval(599)
        session.tick()
        XCTAssertTrue(session.isActive)

        clock = clock.addingTimeInterval(1)
        session.tick()
        XCTAssertFalse(session.isActive)
        XCTAssertTrue(backend.held.isEmpty)
    }

    func testRestartReplacesAssertions() {
        let session = makeSession()
        session.start(.seconds(60))
        session.start(.indefinite)
        XCTAssertEqual(backend.held.count, 1)
        XCTAssertNil(session.remaining)
    }

    func testTogglingDisplayWhileActiveSwapsAssertions() {
        let session = makeSession()
        session.start(.indefinite)
        session.keepsDisplayAwake = true
        XCTAssertEqual(backend.kinds, [.preventSystemSleep, .preventDisplaySleep])
        session.keepsDisplayAwake = false
        XCTAssertEqual(backend.kinds, [.preventSystemSleep])
    }

    func testRefusedAssertionLeavesSessionInactive() {
        backend.refuse = true
        let session = makeSession()
        session.start(.seconds(60))
        XCTAssertFalse(session.isActive)
        XCTAssertNil(session.endDate)
    }

    func testChangeCallbackFires() {
        let session = makeSession()
        var calls = 0
        session.onChange = { calls += 1 }
        session.start(.indefinite)
        session.stop()
        XCTAssertEqual(calls, 2)
    }

    func testDurationFormatting() {
        XCTAssertEqual(AppDelegate.format(20), "1 min")
        XCTAssertEqual(AppDelegate.format(0), "under 1 min")
        XCTAssertEqual(AppDelegate.format(42 * 60), "42 min")
        XCTAssertEqual(AppDelegate.format(65 * 60), "1 h 05 min")
    }
}
