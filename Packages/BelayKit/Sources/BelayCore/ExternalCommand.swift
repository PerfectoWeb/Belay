import Foundation

/// What another program may ask Belay to do: a Shortcuts action, a
/// `belay://` link, or the `belay` command, which is that link with a shell
/// around it.
///
/// Deliberately two verbs. Both map onto what the mode picker already does,
/// so nothing here can hold in a way the panel cannot show and undo, and the
/// battery guard and the other releases apply to it unchanged.
public enum ExternalCommand: Sendable, Equatable {
    /// Keep awake for this long, or until released when `nil`.
    case hold(TimeInterval?)
    /// Back to Auto: awake only while an agent works.
    case release

    public static let scheme = "belay"
    /// A link is something a web page can offer too, so a hold asked for this
    /// way is bounded even when the number in it is not.
    public static let durationRange: ClosedRange<TimeInterval> = 60...(24 * 60 * 60)

    /// `belay://hold`, `belay://hold?for=30m`, `belay://hold?minutes=30`,
    /// `belay://release`. Anything else is no command at all: a duration that
    /// does not parse must not turn into "until released".
    public init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme else { return nil }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        switch url.host?.lowercased() {
        case "release":
            self = .release
        case "hold":
            let asked = items.first { $0.name == "for" } ?? items.first { $0.name == "minutes" }
            guard let asked else {
                self = .hold(nil)
                return
            }
            guard let seconds = Self.duration(asked.value ?? "") else { return nil }
            self = .hold(seconds)
        default:
            return nil
        }
    }

    /// `90s`, `30m`, `2h`, or a bare number of minutes. Clamped to the range.
    public static func duration(_ text: String) -> TimeInterval? {
        let trimmed = text.trimmingCharacters(in: .whitespaces).lowercased()
        guard let last = trimmed.last else { return nil }
        let scale: Double
        let digits: Substring
        switch last {
        case "s": (scale, digits) = (1, trimmed.dropLast())
        case "m": (scale, digits) = (60, trimmed.dropLast())
        case "h": (scale, digits) = (3600, trimmed.dropLast())
        default: (scale, digits) = (60, Substring(trimmed))
        }
        guard !digits.isEmpty, digits.allSatisfy(\.isASCII), let number = Double(digits),
            number.isFinite, number > 0
        else { return nil }
        return clamped(number * scale)
    }

    public static func clamped(_ seconds: TimeInterval) -> TimeInterval {
        min(max(seconds, durationRange.lowerBound), durationRange.upperBound)
    }
}
