import AppKit
import BelayProviders
import SwiftUI

/// Configuration for the generic provider: which folders and processes count as
/// "an agent is working" for tools Belay has no first-class support for.
///
/// Presets are data (`GenericPreset.all`), so adding one is an array element in
/// `BelayProviders` and touches nothing here.
struct GenericTargetsSection: View {
    @Binding var targets: [GenericTarget]

    var body: some View {
        SettingsGroup {
            SettingRow(title: "Other tools") {
                Menu("Add a tool…") {
                    ForEach(GenericPreset.all) { preset in
                        Button {
                            add(preset)
                        } label: {
                            Label {
                                Text(preset.displayName)
                            } icon: {
                                Image(presetMark: preset.id)
                            }
                        }
                        // A preset is one tool at one location. Adding Cline
                        // twice does not watch it twice — it watches the same
                        // folder twice and shows the user two identical tiles.
                        // Presets that ask for a folder are the exception: those
                        // are per-project, so Aider in two checkouts is two
                        // legitimate targets.
                        .disabled(isExhausted(preset))
                    }
                }
                .frame(maxWidth: SettingsMetrics.controlWidth, alignment: .leading)
                .accessibilityLabel("Add a tool to watch")
            }

            if targets.isEmpty {
                SettingNote(
                    text: """
                        No other tools added. Other tools use folder activity and \
                        process checks to detect work.
                        """)
            } else {
                SettingRow {
                    GenericTargetGrid(targets: targets, remove: remove)
                }
                SettingNote(
                    text: "Other tools use folder activity and process checks to detect work.")
            }
        }
    }

    /// True when this preset can add nothing new.
    ///
    /// Fixed-path presets watch one place, so one is all there is. A preset that
    /// prompts for a folder can be added once per folder, and is only exhausted
    /// for folders already on the list.
    func isExhausted(_ preset: GenericPreset) -> Bool {
        guard preset.folderPrompt == nil else { return false }
        return targets.contains { $0.webhookIdentifier == preset.id }
    }

    private func add(_ preset: GenericPreset) {
        guard !isExhausted(preset) else { return }
        if let prompt = preset.folderPrompt {
            // The preset cannot know the path — the agent writes wherever you run it.
            pickFolder(prompt: prompt) { adopt(preset, folder: $0) }
            return
        }
        guard WatchedFolderAccess.asksFirst, let expected = preset.expectedFolder() else {
            withAnimation(TargetTileMetrics.arrival) { targets.append(preset.target()) }
            return
        }
        // The preset knows the path and the sandbox still cannot read it: the
        // panel, opened on that folder, is the grant. Without it the tile was
        // added and could never see anything.
        pickFolder(prompt: Self.grantPrompt(for: expected), startingAt: expected) {
            adopt(preset, folder: $0)
        }
    }

    static func grantPrompt(for folder: URL) -> String {
        let shown = GenericProvider.abbreviated(folder)
        return String(localized: "Let Belay read \(shown) so it can see that agent work.")
    }

    /// Not private: the test for the folder-prompt path calls this instead of
    /// driving a real open panel, which no test can do.
    func adopt(_ preset: GenericPreset, folder: URL) {
        let watched = preset.target(folder: folder)
        // The same folder chosen twice is the same target, whatever the panel
        // said. Nothing is watched harder for being listed twice.
        guard !targets.contains(where: { $0.watchedFolder == watched.watchedFolder }) else { return }
        // Before the target is stored, and from here rather than from wherever
        // it is saved: taking the bookmark needs the scope the open panel just
        // handed this process, and that scope does not survive the trip.
        WatchedFolderAccess.remember(folder)
        withAnimation(TargetTileMetrics.arrival) { targets.append(watched) }
    }

    /// Not private: the tiles' remove buttons route through here, and the test
    /// proving the right target goes calls it rather than faking a click.
    func remove(_ target: GenericTarget) {
        // The grant goes with the target. A bookmark for a folder nothing
        // watches any more is an open door nobody is using.
        if let folder = target.watchedFolder { WatchedFolderAccess.forget(folder) }
        withAnimation(TargetTileMetrics.departure) { targets.removeAll { $0.id == target.id } }
    }

    /// A sheet on the Settings window, never `runModal()`.
    ///
    /// This is reached from a `Menu` action, so a modal session would be nested
    /// inside `NSMenu`'s own tracking loop: the main run loop stops for as long
    /// as the user browses, which freezes the panel and leaves the menu bar icon
    /// showing whatever state it was last drawn in — it can say "working" while
    /// nothing is. The same nesting is a known way to get a picker that opens
    /// unresponsive or behind its window, and in the sandboxed build the call is
    /// a synchronous round trip to the open-and-save panel service, which on a
    /// cold launch is a hard freeze rather than a stutter.
    private func pickFolder(
        prompt: String, startingAt folder: URL? = nil, then adopt: @escaping (URL) -> Void
    ) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        if let folder {
            // These live in dot-folders; unseen, the panel opens on nothing.
            panel.showsHiddenFiles = true
            panel.directoryURL = folder
        }
        panel.message = prompt
        panel.prompt = String(localized: "Watch")

        let finish: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let url = panel.url else { return }
            adopt(url)
        }
        // Every window-presenting path in this app activates first; without it
        // the sheet arrives behind whatever the user was looking at.
        NSApp.activate(ignoringOtherApps: true)
        guard let window = Self.hostWindow else {
            // No Settings window means no sheet to hang, which should not happen
            // — but dropping the user's click silently would be worse.
            panel.begin(completionHandler: finish)
            return
        }
        panel.beginSheetModal(for: window, completionHandler: finish)
    }

    /// The window this section is hosted in. A SwiftUI view has no route to its
    /// own `NSWindow`, and `SettingsWindow` already stamps an identifier for
    /// exactly this kind of lookup.
    ///
    /// Visible, not merely first. A closed settings window stays in
    /// `NSApp.windows` until AppKit gets round to letting go of it, so opening
    /// settings a second time can leave two windows wearing this identifier and
    /// `first` is then a coin toss. Losing that toss attaches the folder sheet
    /// to a window nobody can see, which looks exactly like the picker failing
    /// to open. A test caught this as an intermittent failure long before
    /// anyone would have reported it as a bug.
    static var hostWindow: NSWindow? {
        NSApp.windows.first { $0.identifier == SettingsWindow.windowIdentifier && $0.isVisible }
    }
}
