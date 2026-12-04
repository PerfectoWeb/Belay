import AppIntents
import BelayCore
import Foundation

/// Belay's actions in the Shortcuts app. Each one does what the panel's mode
/// picker does and nothing else, so an automation cannot put Belay in a state
/// its own interface does not show.
struct KeepAwakeIntent: AppIntent {
    static let title: LocalizedStringResource = "Keep Mac Awake"
    static let description = IntentDescription(
        "Keeps your Mac awake for a set time, or until you let it sleep again.")
    static let openAppWhenRun = false

    @Parameter(
        title: "Duration",
        description: "Leave empty to keep awake until you run Let Mac Sleep.",
        defaultUnit: .minutes,
        supportsNegativeNumbers: false)
    var duration: Measurement<UnitDuration>?

    @MainActor
    func perform() async throws -> some IntentResult {
        let seconds = duration.map { $0.converted(to: .seconds).value }
        if let seconds, seconds <= 0 { throw BelayIntentError.durationNotPositive }
        try await BelayIntentError.run(.hold(seconds))
        return .result()
    }
}

struct LetSleepIntent: AppIntent {
    static let title: LocalizedStringResource = "Let Mac Sleep"
    static let description = IntentDescription(
        "Returns Belay to Auto: your Mac stays awake only while an agent is working.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        try await BelayIntentError.run(.release)
        return .result()
    }
}

struct IsHoldingIntent: AppIntent {
    static let title: LocalizedStringResource = "Is Belay Keeping Mac Awake"
    static let description = IntentDescription(
        "Tells you whether Belay is keeping your Mac awake right now.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        try await BelayIntentError.waitForApp()
        return .result(value: ExternalControl.shared.isHolding)
    }
}

enum BelayIntentError: Error, CustomLocalizedStringResourceConvertible {
    case notReady
    case durationNotPositive

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .notReady: "Belay is still starting. Try again in a moment."
        case .durationNotPositive: "The duration has to be longer than zero."
        }
    }

    /// Shortcuts may launch Belay to run an action, and the action can arrive
    /// before the app has finished wiring itself up.
    @MainActor
    static func waitForApp() async throws {
        for _ in 0..<50 where ExternalControl.shared.controller == nil {
            try await Task.sleep(for: .milliseconds(100))
        }
        guard ExternalControl.shared.controller != nil else { throw notReady }
    }

    @MainActor
    static func run(_ command: ExternalCommand) async throws {
        try await waitForApp()
        ExternalControl.shared.perform(command, from: "shortcut")
    }
}
