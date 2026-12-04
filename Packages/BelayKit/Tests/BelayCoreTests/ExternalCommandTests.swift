import Foundation
import Testing

@testable import BelayCore

@Suite("ExternalCommand")
struct ExternalCommandTests {
    private func command(_ text: String) -> ExternalCommand? {
        URL(string: text).flatMap(ExternalCommand.init(url:))
    }

    @Test("The two verbs parse, with and without a duration")
    func verbs() {
        #expect(command("belay://release") == .release)
        #expect(command("belay://hold") == .hold(nil))
        #expect(command("belay://hold?for=30m") == .hold(1800))
        #expect(command("belay://hold?for=2h") == .hold(7200))
        #expect(command("belay://hold?for=90s") == .hold(90))
        #expect(command("belay://hold?minutes=45") == .hold(2700))
        #expect(command("BELAY://HOLD?for=1H") == .hold(3600))
    }

    @Test("A duration that does not parse is no command, never an unbounded hold")
    func badDurationIsRejected() {
        for text in ["", "abc", "-5", "0", "5x", "1e400", "nan", "30 m m", "٣٠"] {
            var parts = URLComponents(string: "belay://hold")
            parts?.queryItems = [URLQueryItem(name: "for", value: text)]
            #expect(parts?.url.flatMap(ExternalCommand.init(url:)) == nil, "\(text)")
        }
    }

    @Test("A link cannot ask for more than a day or less than a minute")
    func durationsAreClamped() {
        #expect(command("belay://hold?for=1s") == .hold(60))
        #expect(command("belay://hold?for=9999h") == .hold(86_400))
    }

    @Test("Other schemes and unknown verbs are not commands")
    func strangersAreIgnored() {
        #expect(command("https://hold") == nil)
        #expect(command("belay://quit") == nil)
        #expect(command("belay://") == nil)
        #expect(command("belay:hold") == nil)
    }
}
