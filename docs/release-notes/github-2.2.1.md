- **Presets work in the App Store build.** A preset with a known folder (Gemini CLI, OpenCode, Cline, Pi, Cursor, Ollama) was added pointing into the app's sandbox container and without a folder grant, so it never saw anything. Adding one now opens the folder panel on the tool's folder in your home, and choosing it is the grant. A preset added by 2.2.0 is moved to the right path at launch. Reported in [#11](https://github.com/PerfectoWeb/Belay/issues/11).

- **Fix asks for the right folder.** In the App Store build, "Fix" on a tool under Other tools asked for the Claude Code folder, and a folder chosen there was stored as Claude Code's. It now opens on that tool's own folder.

The direct build was not affected: it reads these folders without asking. It moves to 2.2.1 to keep both builds on one version.
