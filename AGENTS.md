# MarkdownViewr.Windows

Level: Installed by others

Read [AGENTS.workflow.md](AGENTS.workflow.md) and [AGENTS.project.md](AGENTS.project.md) before starting. The project rules there apply to every agent.

Use `KofTwentyTwo/standards` on `main` at `~/.local/share/standards`. For a fresh copy, run `git clone --depth 1 --branch main git@git.kof22.com:KofTwentyTwo/standards.git ../kof-standards` in bash.
Read `CORE.md`, `practice/agents.md`, `code/README.md` and `practice/changes.md`. For the files you change, see `code/csharp.md`, `code/shell.md`, `code/typescript.md`.

## Commands

```bash
dotnet build MarkdownViewr.Windows.slnx -p:Platform=x64 -warnaserror && dotnet test tests/MarkdownViewr.Windows.Core.Tests
```

## Map

`src/` separates renderer logic from the Windows shell. `tests/` and `build/` hold desktop tests and coverage tools.

## Traps

Treat Markdown and WebView messages as untrusted. Reserve UI tests for an idle interactive Windows desktop.

## Differences

None.
