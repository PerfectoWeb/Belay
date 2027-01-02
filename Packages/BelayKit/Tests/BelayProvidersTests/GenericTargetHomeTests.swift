import BelaySupport
import Foundation
import Testing

@testable import BelayProviders

/// Where a preset's folder is, and how a target stored in the wrong place is
/// put right. The App Store build kept presets inside its own container.
@Suite("Generic targets and the two homes")
struct GenericTargetHomeTests {
    private let home = URL(fileURLWithPath: "/Users/someone", isDirectory: true)
    private let container = URL(
        fileURLWithPath: "/Users/someone/Library/Containers/app/Data", isDirectory: true)

    private func preset(_ id: String) throws -> GenericPreset {
        try #require(GenericPreset.all.first { $0.id == id })
    }

    @Test("A preset with a known path expects it under the home it is given")
    func expectedFolderIsUnderHome() throws {
        let folder = try #require(try preset("opencode").expectedFolder(home: home))
        #expect(folder.path == "/Users/someone/.local/share/opencode")
        #expect(try preset("aider").expectedFolder(home: home) == nil)
    }

    @Test("The default home is the account's, not Foundation's")
    func defaultHomeIsTheRealOne() throws {
        let folder = try #require(try preset("cursor").target().watchedFolder)
        #expect(folder.path.hasPrefix(UserHome.real.path + "/"))
    }

    @Test("A folder the user picked wins over the one the preset expects")
    func pickedFolderWins() throws {
        let picked = URL(fileURLWithPath: "/Volumes/Work/opencode", isDirectory: true)
        let target = try preset("opencode").target(home: home, folder: picked)
        #expect(target.watchedFolder == picked)
        #expect(target.webhookIdentifier == "opencode")
    }

    @Test("A target stored inside the container moves to the same path under home")
    func containerPathMovesOut() {
        let stored = GenericTarget(
            displayName: "OpenCode",
            watchedFolder: container.appendingPathComponent(".local/share/opencode"))
        let moved = stored.movedOutOfContainer(container: container, home: home)
        #expect(moved.watchedFolder?.path == "/Users/someone/.local/share/opencode")
        #expect(moved.id == stored.id)
    }

    @Test("A target elsewhere, or a build with one home, is left alone")
    func otherPathsStay() {
        let elsewhere = GenericTarget(
            displayName: "Aider", watchedFolder: URL(fileURLWithPath: "/Volumes/Work/site"))
        #expect(elsewhere.movedOutOfContainer(container: container, home: home) == elsewhere)
        let direct = GenericTarget(
            displayName: "OpenCode",
            watchedFolder: home.appendingPathComponent(".local/share/opencode"))
        #expect(direct.movedOutOfContainer(container: home, home: home) == direct)
        let processOnly = GenericTarget(displayName: "Ollama", processName: "ollama")
        #expect(processOnly.movedOutOfContainer(container: container, home: home) == processOnly)
    }

    @Test("A folder under either home reads as a tilde path")
    func abbreviationCoversTheRealHome() {
        let folder = UserHome.real.appendingPathComponent(".pi/agent/sessions")
        #expect(GenericProvider.abbreviated(folder) == "~/.pi/agent/sessions")
        #expect(GenericProvider.abbreviated(URL(fileURLWithPath: "/Volumes/Work/x")) == "/Volumes/Work/x")
    }
}
