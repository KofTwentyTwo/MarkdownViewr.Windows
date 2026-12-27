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
| `mdv notes.md` | Plain text on standard output |
| `mdv --text notes.md` | Readable text without terminal commands |
| `mdv --outline notes.md` | One heading per line with its Markdown depth |
| `mdv --html notes.md` | Sanitized HTML with external resources blocked by the document policy |
| `mdv --help`, `mdv --version` | Usage or build version |

Use `-` for standard input. With no arguments, redirected input is read automatically.
For a filename starting with a dash use a path such as `./-notes.md`. Input must be UTF-8,
at most 16 Mi UTF-16 code units. Output goes to stdout, diagnostics to stderr.
Exit codes are 0 for success, 1 for a document or I/O error, 2 for usage.

## Develop

Run `dotnet test tests/MarkdownViewr2.Cli.Tests` from the root. The [platform guide](../docs/platforms.md)
covers the graphical reader and what has been tested. Report bugs via the [project](https://git.kof22.com/KofTwentyTwo/MarkdownViewr.Windows/issues).
