import BelaySupport
import Foundation

extension GenericTarget {
    /// The same target with its folder moved out of the sandbox container.
    ///
    /// Presets used to build their path from Foundation's home, which inside
    /// the sandbox is the container: the App Store build stored
    /// `…/Containers/…/Data/.local/share/opencode`, a folder no tool writes to
    /// and no grant can make useful. Outside the sandbox the two homes are the
    /// same folder and nothing moves.
    public func movedOutOfContainer(
        container: URL = FileManager.default.homeDirectoryForCurrentUser,
        home: URL = UserHome.real
    ) -> GenericTarget {
        let inside = container.standardizedFileURL.path
        let outside = home.standardizedFileURL.path
        guard inside != outside, let folder = watchedFolder?.standardizedFileURL.path,
            folder.hasPrefix(inside + "/")
        else { return self }
        var moved = self
        moved.watchedFolder = URL(
            fileURLWithPath: outside + folder.dropFirst(inside.count), isDirectory: true)
        return moved
    }
}
