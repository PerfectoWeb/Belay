import AppKit
import SwiftUI

/// The one piece of automation that needs a step from the user: putting the
/// bundled `belay` command on the shell's path. Belay does not write outside
/// its own folders by itself, so it hands over the line and lets Terminal ask
/// for the password.
struct AutomationRow: View {
    @State private var copied = false

    var body: some View {
        SettingRow(
            title: "Automation",
            explanation: """
                Shortcuts actions and belay:// links work with no setup. For \
                the belay command, paste this line into Terminal once.
                """
        ) {
            Button(copied ? "Copied" : "Copy Install Command") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(Self.installCommand, forType: .string)
                Feedback.play(.tick)
                copied = true
                Task {
                    try? await Task.sleep(for: .seconds(2))
                    copied = false
                }
            }
            .controlSize(.small)
        }
    }

    /// A link rather than a copy, so the command follows the app through updates.
    static var installCommand: String {
        let script =
            Bundle.main.url(forResource: "belay", withExtension: nil)?.path
            ?? Bundle.main.bundlePath + "/Contents/Resources/belay"
        return "sudo mkdir -p /usr/local/bin && sudo ln -sf '\(script)' /usr/local/bin/belay"
    }
}
