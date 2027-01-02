import BelaySupport
import Foundation

/// A pre-filled `GenericTarget`, shipped as data.
///
/// Presets are not code and make no claims: a wrong path costs the user one
/// edit and a "needs setup" badge — never a release. `PROJECT_STATE` D4 kept
/// Codex CLI in this list for a year for exactly that reason; it graduated to
/// `CodexProvider` the day its rollout format was verified on a real install.
public struct GenericPreset: Sendable, Equatable, Identifiable {
    /// Where the preset expects the agent's working files to be.
    public enum Folder: Sendable, Equatable {
        /// A fixed path relative to the user's home directory.
        case home(String)
        /// The preset cannot know the path — the agent writes into whichever
        /// project you run it in. The UI asks for it with this prompt.
        case userPicked(String)
    }

    public let id: String
    public let displayName: String
    public let summary: String
    public let folder: Folder
    public let processName: String?
    public var pathFilter: String?
    public var busyAbove: Double?

    /// The prompt for an open panel, or `nil` if the preset fills the path in.
    public var folderPrompt: String? {
        guard case .userPicked(let prompt) = folder else { return nil }
        return prompt
    }

    /// Where this preset's tool keeps its files, or `nil` if only the user
    /// knows. The account's home, not Foundation's: inside the sandbox that one
    /// is the container, where no tool has ever written anything.
    public func expectedFolder(home: URL = UserHome.real) -> URL? {
        guard case .home(let relative) = folder else { return nil }
        return home.appendingPathComponent(relative, isDirectory: true)
    }

    public func target(
        home: URL = UserHome.real,
        folder pickedFolder: URL? = nil
    ) -> GenericTarget {
        let watched: URL? = pickedFolder ?? expectedFolder(home: home)
        return GenericTarget(
            displayName: displayName,
            watchedFolder: watched,
            processName: processName,
            webhookIdentifier: id,
            pathFilter: pathFilter,
            busyAbove: busyAbove)
    }
}

extension GenericPreset {
    /// Adding a preset is adding one element to this array. No new type, no new
    /// file, no UI change — that is the whole point of the generic provider.
    /// The preset whose name is the one given, if any.
    ///
    /// Matched on the display name with case and spacing removed, and on the id
    /// as well, because "Gemini CLI", "gemini cli" and "gemini" are all the same
    /// answer. Nothing fuzzier than that: a row wearing the wrong vendor's mark
    /// is worse than a row wearing none.
    public static func matching(name: String) -> GenericPreset? {
        func flattened(_ text: String) -> String {
            text.lowercased().filter { !$0.isWhitespace }
        }
        let wanted = flattened(name)
        return all.first { flattened($0.displayName) == wanted || $0.id == wanted }
    }

    /// The menu shows this order: the big CLIs first, then the rest. Codex and
    /// Copilot are deliberately absent: each has a first-class provider now,
    /// and a preset row beside one would report every session twice.
    public static let all: [GenericPreset] = [
        GenericPreset(
            id: "gemini",
            displayName: "Gemini CLI",
            summary: "Watches ~/.gemini, where the CLI keeps its session state.",
            folder: .home(".gemini"),
            processName: "gemini"),
        // OpenCode keeps everything in one SQLite database whose WAL sits at
        // the root of this folder; writes land there at every tool call and
        // message boundary while a turn runs. The log/ subfolder also churns
        // while the app is merely open, which the process filter and the
        // idle window absorb.
        GenericPreset(
            id: "opencode",
            displayName: "OpenCode",
            summary: "Watches ~/.local/share/opencode, where OpenCode keeps its sessions.",
            folder: .home(".local/share/opencode"),
            processName: "opencode"),
        GenericPreset(
            id: "aider",
            displayName: "Aider",
            summary: """
                Aider writes its chat and input history into the project it is \
                running in, so point Belay at that folder.
                """,
            folder: .userPicked("Choose the project folder you run Aider in"),
            processName: "aider"),
        GenericPreset(
            id: "cline",
            displayName: "Cline (VS Code)",
            summary: """
                Watches Cline's task storage inside VS Code. No process name: the \
                editor stays open long after the agent has stopped working. The \
                Cline CLI needs no tile: it is built in above.
                """,
            folder: .home(
                "Library/Application Support/Code/User/globalStorage/saoudrizwan.claude-dev/tasks"),
            processName: nil),
        // Asked for in issue #3 by somebody already running Pi through the
        // generic provider with exactly these values, which is better
        // evidence than any preset above shipped with.
        GenericPreset(
            id: "pi",
            displayName: "Pi",
            summary: "Watches ~/.pi/agent/sessions, where Pi keeps its session files.",
            folder: .home(".pi/agent/sessions"),
            processName: "pi"),
        // The path comes from issue #10, read off a real install: one .jsonl
        // per chat under <project>/agent-transcripts/. The filter matters,
        // because the same project folders hold terminal and MCP state that
        // churns while the editor is merely open. No process name: the
        // editor outlives the agent, and the agent CLI runs without it.
        GenericPreset(
            id: "cursor",
            displayName: "Cursor",
            summary: "Watches the agent transcripts Cursor keeps under ~/.cursor/projects.",
            folder: .home(".cursor/projects"),
            processName: nil,
            pathFilter: "agent-transcripts"),
        // A model server writes nothing while it generates, so this one is
        // read by processor time: the server and its runners share the name.
        GenericPreset(
            id: "ollama",
            displayName: "Ollama",
            summary: "Holds while Ollama is generating, judged by how busy its processes are.",
            folder: .home(".ollama"),
            processName: "ollama",
            busyAbove: 0.1)
    ]
}
