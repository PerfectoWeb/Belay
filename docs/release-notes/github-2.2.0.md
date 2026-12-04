- **Automation.** Control Belay with three Shortcuts actions (Keep Mac Awake, Let Mac Sleep, Is Belay Keeping Mac Awake), `belay://hold` and `belay://release` links, or the `belay` command. Use `belay hold 45m`, `belay release`, and `belay status` from scripts or agents. These use the same controls as the mode picker. Timed holds return to Auto when the timer ends. See [the automation guide](https://github.com/PerfectoWeb/Belay/blob/main/docs/AUTOMATION.md).

- **Cursor preset.** Detects activity from Cursor’s agent transcripts in `~/.cursor/projects`. Having the editor open alone won’t keep your Mac awake.

- **Ollama preset.** Keeps your Mac awake while a local model generates a response, using process activity instead of file changes. You can use the same detection method for other tools.

- **Keep your Mac reachable.** With Closed-lid hold enabled, your Mac can stay awake while plugged in, even when no agent is working, so you can access it from another device. It can still sleep if it gets too hot. Direct build only.