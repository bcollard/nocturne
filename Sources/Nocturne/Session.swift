import Foundation

/// One "stay awake" session: which assertions are held and when they end.
///
/// The session never polls. A single timer fires at the end date; `tick()` is
/// also called whenever the menu opens, so the remaining time shown is fresh.
@MainActor
final class Session {
    enum Length: Equatable {
        case indefinite
        case seconds(TimeInterval)
    }

    enum EndReason: Equatable {
        /// The user chose Allow Sleep, or started a new session.
        case user
        /// A timed session ran out.
        case expired
        /// The battery fell to the configured threshold.
        case lowBattery
    }

    /// Text shown next to the assertion in `pmset -g assertions`.
    static let reason = "Nocturne is keeping this Mac awake"

    private(set) var isActive = false
    /// Nil while inactive or for an indefinite session.
    private(set) var endDate: Date?

    /// Applies at once to a running session.
    var keepsDisplayAwake: Bool {
        didSet {
            guard isActive, keepsDisplayAwake != oldValue else { return }
            releaseAll()
            acquire()
            onChange?()
        }
    }

    /// Called after every state change, on the main actor.
    var onChange: (() -> Void)?
    /// Called when a session starts (not when one replaces another's timer).
    var onStart: (() -> Void)?
    /// Called when a running session ends, with the reason.
    var onEnd: ((EndReason) -> Void)?

    private let backend: AssertionBackend
    private let now: () -> Date
    private let scheduleTimers: Bool
    private var heldIDs: [UInt32] = []
    private var timer: Timer?

    init(
        backend: AssertionBackend = IOKitAssertionBackend(),
        keepsDisplayAwake: Bool = false,
        now: @escaping () -> Date = Date.init,
        scheduleTimers: Bool = true
    ) {
        self.backend = backend
        self.keepsDisplayAwake = keepsDisplayAwake
        self.now = now
        self.scheduleTimers = scheduleTimers
    }

    /// Starts a session, replacing any running one.
    func start(_ length: Length) {
        releaseAll()
        timer?.invalidate()
        timer = nil

        acquire()
        isActive = !heldIDs.isEmpty

        if isActive { onStart?() }

        switch length {
        case .indefinite:
            endDate = nil
        case .seconds(let seconds):
            endDate = isActive ? now().addingTimeInterval(seconds) : nil
            if isActive, scheduleTimers {
                let timer = Timer(fire: endDate!, interval: 0, repeats: false) { [weak self] _ in
                    MainActor.assumeIsolated { self?.tick() }
                }
                timer.tolerance = 1
                RunLoop.main.add(timer, forMode: .common)
                self.timer = timer
            }
        }
        onChange?()
    }

    func stop(reason: EndReason = .user) {
        guard isActive else { return }
        releaseAll()
        timer?.invalidate()
        timer = nil
        isActive = false
        endDate = nil
        onEnd?(reason)
        onChange?()
    }

    /// Ends the session if its time is up.
    func tick() {
        if isActive, let endDate, now() >= endDate {
            stop(reason: .expired)
        }
    }

    /// Seconds left, or nil for an inactive or indefinite session.
    var remaining: TimeInterval? {
        guard isActive, let endDate else { return nil }
        return max(0, endDate.timeIntervalSince(now()))
    }

    private func acquire() {
        let kinds: [AssertionKind] = keepsDisplayAwake
            ? [.preventSystemSleep, .preventDisplaySleep]
            : [.preventSystemSleep]
        heldIDs = kinds.compactMap { backend.create($0, reason: Self.reason) }
    }

    private func releaseAll() {
        heldIDs.forEach(backend.release)
        heldIDs = []
    }
}
