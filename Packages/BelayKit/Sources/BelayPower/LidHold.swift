import Foundation

/// Decides when the kernel's `SleepDisabled` flag should be up, and why it
/// must come down. Pure for the same reason `NightDimming` is: the flag is
/// privileged and dangerous, so every rule about it lives where tests run.
///
/// The shape, from docs/ROADMAP: Belay's ordinary hold is an idle-sleep
/// assertion and lid close is not idle sleep. The only lever is the kernel
/// flag, which needs root and outlives the process that set it — so a
/// privileged helper holds it only while the app keeps saying "still here",
/// and this type is the app's side of that sentence: it decides what to say.
///
/// Two guards, both required, neither optional (docs/ROADMAP):
/// - A hard cap on how long the flag may stay set.
/// - A thermal release: `serious` clears the flag and lets the Mac sleep.
///   It applies **only** while the lid is closed. With the lid open,
///   `serious` happens during an ordinary compile, and releasing there
///   would kill the run Belay exists to protect.
public struct LidHold: Sendable, Equatable {
    public struct Sample: Sendable {
        /// The opt-in is on. Direct builds only; the sandboxed build never
        /// constructs any of this.
        public var enabled: Bool
        /// Belay is holding for real work. The flag rides the hold: up before
        /// the lid closes, down when the work is done.
        public var holding: Bool
        /// From `Clamshell`, which already ships in both channels.
        public var lidClosed: Bool
        /// `ProcessInfo.thermalState` at `serious` or worse.
        public var thermalSerious: Bool
        /// The user asked for the Mac to stay reachable and it is on power:
        /// a reason to hold with no agent working, and one the time cap does
        /// not apply to. Heat still releases it.
        public var stayReachable: Bool
        public var now: Date
        /// A monotonic reading (`ProcessInfo.systemUptime`), which is what the
        /// cap is measured on: a privileged flag must not stay up longer
        /// because somebody moved the date back. The wall clock stays for
        /// records; this one is for arithmetic. It pauses during system sleep,
        /// which is correct here — a sleeping Mac is not being held.
        public var monotonic: TimeInterval

        public init(
            enabled: Bool,
            holding: Bool,
            lidClosed: Bool,
            thermalSerious: Bool,
            stayReachable: Bool = false,
            now: Date,
            monotonic: TimeInterval
        ) {
            self.enabled = enabled
            self.holding = holding
            self.lidClosed = lidClosed
            self.thermalSerious = thermalSerious
            self.stayReachable = stayReachable
            self.now = now
            self.monotonic = monotonic
        }
    }

    public enum ReleaseReason: Sendable, Equatable {
        /// The hold ended or the setting was turned off: the ordinary way down.
        case done
        /// The Mac ran hot with the lid shut. Recorded in Statistics the way a
        /// battery release is (docs/ROADMAP).
        case thermal
        /// The hard cap. Past it Belay is guessing, not observing.
        case capReached
    }

    public enum Command: Sendable, Equatable {
        case engage
        case release(ReleaseReason)
    }

    /// How long the flag may stay up in one stretch, ever.
    public var cap: TimeInterval

    public private(set) var engagedSince: Date?
    /// The monotonic reading at engage; the cap counts from here.
    private var engagedAtMonotonic: TimeInterval?
    /// Set when the cap or the thermal guard fired; cleared only once the hold
    /// ends. Without this the flag would go straight back up on the next tick,
    /// and the guard would have capped nothing — the same trap
    /// `ActivityCoordinator.capTripped` exists for.
    private var tripped = false

    public init(cap: TimeInterval = 4 * 60 * 60) {
        self.cap = cap
    }

    public var isEngaged: Bool { engagedSince != nil }

    public mutating func evaluate(_ sample: Sample) -> Command? {
        let wanted = sample.holding || sample.stayReachable
        if engagedSince != nil {
            if !sample.enabled || !wanted {
                disengage()
                tripped = false
                return .release(.done)
            }
            if sample.thermalSerious && sample.lidClosed {
                disengage()
                tripped = true
                return .release(.thermal)
            }
            // On power for reachability the cap does not run, and it starts
            // from zero the moment that reason goes away with work still on.
            if sample.stayReachable {
                engagedAtMonotonic = sample.monotonic
                return nil
            }
            if let began = engagedAtMonotonic, sample.monotonic - began >= cap {
                disengage()
                tripped = true
                return .release(.capReached)
            }
            return nil
        }

        // A guard that fired stays fired until the work itself ends; only a
        // fresh hold earns a fresh flag.
        if tripped {
            if !wanted || !sample.enabled { tripped = false }
            return nil
        }
        guard sample.enabled, wanted else { return nil }
        // Not a release rule while engaged with the lid open — see above —
        // but no reason to raise the flag on a machine already running hot
        // with the lid shut.
        guard !(sample.thermalSerious && sample.lidClosed) else { return nil }
        engagedSince = sample.now
        engagedAtMonotonic = sample.monotonic
        return .engage
    }

    private mutating func disengage() {
        engagedSince = nil
        engagedAtMonotonic = nil
    }
}
