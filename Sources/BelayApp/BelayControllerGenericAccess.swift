import AppKit
import BelayProviders
import BelaySupport
import Foundation

/// The panel's "Fix" for a tool added under "Other tools".
extension BelayController {
    /// Asks for the first watched folder this build cannot read, with the
    /// panel opened on that folder.
    ///
    /// It used to fall through to the Claude Code request: the picker opened on
    /// `~/.claude`, and a folder chosen there was stored as Claude Code's.
    func requestGenericAccess() {
        let access = WatchedFolderAccess.provider
        let wanted = providers.targets.compactMap(\.watchedFolder).first {
            !access.hasAccess(to: $0)
        }
        guard let wanted else { return }
        let picked = ClaudeFolderPanel.run(
            startingAt: wanted,
            message: GenericTargetsSection.grantPrompt(for: wanted),
            prompt: String(localized: "Watch Folder"))
        guard let picked else { return }
        // The folder itself or one above it. Anything else is a grant for a
        // place nothing watches, and keeping it would be an open door.
        guard BookmarkFileAccess.covers(picked, wanted) else { return }
        WatchedFolderAccess.remember(picked)
        Task { [providers, weak self] in
            await providers.updateTargets(providers.targets)
            await self?.publishProviderStatus()
        }
    }
}
