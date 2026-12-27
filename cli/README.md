# mdv

Read Markdown without launching a window. This MarkdownViewr2 preview uses the Windows
reader's Markdown parser, frontmatter handling, HTML sanitizer and heading index.
It reads one snapshot and never writes to the document. Plain text shows link labels and
image descriptions. Ordered lists restart at 1 because the shared sanitizer removes custom
start values. Outline titles collapse whitespace to keep each heading on a single line.

## Quick start

With the .NET 10 SDK specified in [global.json](../global.json), run from the repository root.

```bash
dotnet restore cli --locked-mode
dotnet run --project cli --no-restore -- README.md
dotnet run --project cli --no-restore -- --outline README.md
git show HEAD:README.md | dotnet run --project cli --no-restore -- --html -
```

Use `dotnet publish cli -c Release --no-self-contained -o artifacts/mdv` on the target desktop.
Keep the output together and put that directory on your PATH. Running it requires .NET 10.

| Command | Result |
| --- | --- |
| `mdv notes.md` | Interactive reader in a terminal, plain text when either stream is redirected |
| `mdv --tui notes.md` | Require a file and interactive terminal |
| `mdv --text notes.md` | Readable text without terminal commands |
| `mdv --outline notes.md` | One heading per line with its Markdown depth |
| `mdv --html notes.md` | Sanitized HTML with external resources blocked by the document policy |
| `mdv --help`, `mdv --version` | Usage or build version |

Use `-` for standard input. With no arguments, redirected input is read automatically.
For a filename starting with a dash use a path such as `./-notes.md`. Input must be UTF-8,
at most 16 Mi UTF-16 code units. Output goes to stdout, diagnostics to stderr.
Exit codes are 0 for success, 1 for a document or I/O error, 2 for usage and 130 for Ctrl+C in the reader.

Use an ANSI terminal with alternate-screen support. Press **j/k** to scroll, **h/l** to pan,
**Space/Page Up** to page, **g/G** to jump to either end, **?** for help and **q/Esc** to quit.
A trailing `>` marks a clipped line. The reader displays tabs as four spaces. Set `TERM=dumb`
to disable automatic interaction. An unset TERM on Linux or macOS also selects plain text.
On Windows, the reader enables virtual terminal output and restores the previous mode on exit.
If the console refuses it, automatic mode prints plain text and explicit `--tui` returns 2.
On Unix, HUP, INT, QUIT and TERM exit with 128 plus the signal number. A lost terminal
returns 129 when the reader can no longer write to the screen.

## Develop

Run `dotnet test tests/MarkdownViewr2.Cli.Tests` from the root. On Linux and macOS, follow it
with `uvx --python 3.13 pytest@8.4.2 -q tests/test_terminal.py` for the interactive tests.
The [pager](../tui/Pager.cs) builds into the command. The [platform guide](../docs/platforms.md)
covers the graphical reader and what has been tested. Report bugs via the [project](https://git.kof22.com/KofTwentyTwo/MarkdownViewr.Windows/issues).
