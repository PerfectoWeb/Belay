import AppKit
import BelayCore
import BelaySettings

/// The one door other programs come through: Shortcuts actions, `belay://`
/// links, and the `belay` command built on those links.
///
/// It owns nothing but the way back. A timed hold asked for from outside
/// switches the mode to Always on with a timer, exactly as the panel would,
/// and when that timer runs out the mode returns to Auto, because a script
/// that asked for half an hour did not ask for the picker to stay moved.
@MainActor
final class ExternalControl {
    static let shared = ExternalControl()
    private static let deadlineKey = "externalHoldDeadline"

    weak var controller: BelayController?
    private var wayBack: Task<Void, Never>?

    private var deadline: Date? {
        get { UserDefaults.standard.object(forKey: Self.deadlineKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: Self.deadlineKey) }
    }

    /// Called once the controller is running; picks up a hold a relaunch cut across.
    func attach(_ controller: BelayController) {
        self.controller = controller
        scheduleWayBack()
    }

    var isHolding: Bool { controller?.state.isHolding ?? false }

    @discardableResult
    func perform(_ command: ExternalCommand, from source: String) -> Bool {
        guard let controller else { return false }
        switch command {
        case .hold(let duration):
            let asked = duration.map { "\(Int($0))" } ?? "none"
            Diagnostics.note("external hold from=\(source) seconds=\(asked)")
            // An Always on with no timer is already "until released": a
            // shorter request must not put a bound on what the user chose.
            if controller.settings.mode == .alwaysOn, controller.settings.alwaysOnTimer == nil {
                return true
            }
            if controller.settings.mode != .alwaysOn { controller.setMode(.alwaysOn) }
            if let duration {
                let bounded = ExternalCommand.clamped(duration)
                controller.setAlwaysOnTimer(bounded)
                deadline = Date().addingTimeInterval(bounded)
                scheduleWayBack()
            }
        case .release:
            Diagnostics.note("external release from=\(source)")
            deadline = nil
            wayBack?.cancel()
            if controller.settings.mode != .auto { controller.setMode(.auto) }
        }
        return true
    }

    private func scheduleWayBack() {
        wayBack?.cancel()
        guard let deadline else { return }
        wayBack = Task { [weak self] in
            // Continuous clock: a Mac that slept through the deadline wakes past it.
            try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow) + 1))
            guard !Task.isCancelled else { return }
            self?.finish(holdEnding: deadline)
        }
    }

    /// Only undoes its own hold: a timer the user has since changed, re-armed
    /// or left has a different deadline and is theirs.
    private func finish(holdEnding expected: Date) {
        deadline = nil
        guard let controller, controller.settings.mode == .alwaysOn,
            let timer = controller.settings.alwaysOnTimer,
            abs(timer.deadline.timeIntervalSince(expected)) < 5
        else { return }
        Diagnostics.note("external hold ended, back to auto")
        controller.setMode(.auto)
    }
}

extension AppDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard let command = ExternalCommand(url: url) else {
                Diagnostics.note("external link ignored")
                continue
            }
            ExternalControl.shared.perform(command, from: "link")
        }
    }
}
