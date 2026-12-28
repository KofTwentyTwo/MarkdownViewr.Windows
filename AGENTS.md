# MarkdownViewr.Windows

Level: Installed by others
App: cross-platform

Read [`practice/cross-platform-apps.md`](https://git.kof22.com/KofTwentyTwo/standards/src/commit/d8b16dc19b4a3e747e44d5a429567e76821c4a85/practice/cross-platform-apps.md) and [the platform guide](docs/platforms.md).

Read [AGENTS.workflow.md](AGENTS.workflow.md) and [AGENTS.project.md](AGENTS.project.md) before starting. The project rules there apply to every agent.

Use `KofTwentyTwo/standards` on `main` at `~/.local/share/standards`. For a fresh copy, run `git clone --depth 1 --branch main git@git.kof22.com:KofTwentyTwo/standards.git ../kof-standards` in bash.
Read `CORE.md`, `practice/agents.md`, `code/README.md` and `practice/changes.md`. For the files you change, see `code/csharp.md`, `code/shell.md`, `code/typescript.md`, `code/python.md`, `code/cpp.md`, `code/swift.md`.

## Commands

After building the renderer, check [Linux](linux/README.md) with `(cd linux && cmake --workflow --preset ci)`.

See [Swift](apple/README.md) for package checks. For the [native renderer](core/README.md), publish first and run `(cd tests/native && cmake --workflow --preset ci)`.
For the desktop command, run `dotnet test tests/MarkdownViewr2.Cli.Tests`. On Linux or macOS also
run `uvx --python 3.13 pytest@8.4.2 -q tests/test_terminal.py`. See [mdv](cli/README.md).

```bash
dotnet build MarkdownViewr.Windows.slnx -p:Platform=x64 -warnaserror && dotnet test tests/MarkdownViewr.Windows.Core.Tests
```

## Map

`apple/` contains the Swift package. `linux/` hosts Qt. `core/` exposes the managed renderer to native hosts. `shared/` holds cross-client fixtures.

`src/` separates renderer logic from the Windows shell. `cli/` hosts the read-only desktop command.
`tui/` contains the keyboard reader.
`tests/` and `build/` hold desktop tests and coverage tools.

## Traps

Treat Markdown and WebView messages as untrusted. Reserve UI tests for an idle interactive Windows desktop.

## Differences

Qt Core, Gui, Widgets and Concurrent use LGPL-3.0 via replaceable system libraries for the standard Linux UI.
SwiftPM removes `Package.resolved` because the Apple package has no external Swift dependencies.
