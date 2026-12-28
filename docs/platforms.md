# MarkdownViewr platforms

The current release is a read-only Windows viewer. Opening a document, searching and changing
the presentation leave the file untouched. Launching a separate editor hands control to that app.

## Graphical readers

| Task | Windows 10 1809 or later, x64 | macOS, iPhone and iPad |
| --- | --- | --- |
| Read a file and follow saved changes | WinUI 3 window | No build in this repository |
| Search, navigate headings and inspect source | Reader and source panes | No build in this repository |
| Print or export a PDF | Print controls | No build in this repository |

Opening a path through Windows file activation launches the graphical reader. The
[native renderer](../core/README.md) also powers the Linux x64 preview.

## Apple integration

The [Swift package](../apple/README.md) uses the same renderer for document snapshots.
The binding and file tests passed on Linux x64 and macOS 27.2.1 Arm64. The test binary targets macOS 14.
Arm64 device and simulator libraries passed Swift link checks targeting iOS 17. Execution on macOS 14, Mac x64 and iOS remains pending. The Mac, iPhone and iPad apps still need
native builds and tests.
The [mobile renderer](../ios/Renderer/README.md) builds from the shared source. The Swift file reader limits reads on a background thread and releases any temporary access before parsing.

## Linux graphical preview

Build the [Qt reader](../linux/README.md) on Debian 13 x64. Open [Trip.md](../shared/Trip.md)
with Ctrl+O. Find Passport with Ctrl+F and Return, then inspect the same content in Source.
The offscreen test covers these panes and error recovery. Live reload, the heading sidebar,
PDF export, packages, desktop accessibility checks and upgrade tests remain pending.

## MarkdownViewr2 terminal preview

The [mdv command](../cli/README.md) and [interactive reader](../tui/Pager.cs) share the existing
.NET core. Read a UTF-8 snapshot, request an outline, or export passive HTML on a desktop with
.NET 10. The terminal has no editor, watcher or print dialog. It is separate from the Windows
installer. There is no mobile build or Shortcut yet.

The development targets are Windows x64, Linux x64 and macOS x64 and Arm64. The terminal tests
run locally on Linux and the Windows workflow runs the pipe tests. The CLI also passed on
[macOS Arm64](https://git.kof22.com/KofTwentyTwo/MarkdownViewr.Windows/pulls/62#issuecomment-23360).
Check minimum desktop OS versions and interactive consoles before release.

Run `dotnet test tests/MarkdownViewr2.Cli.Tests`. Open `README.md` with `mdv --tui`, use **?** for
help, resize the terminal and press **q**. Compare `mdv --outline README.md` with the heading order
in the Windows reader. Pipe a document into `mdv --text -` and confirm no prompt appears.

## Check a document

1. Open a local Markdown file with **Ctrl+O**. Show Contents and Source. Jump to a heading
   and find a word present in both panes.
2. Save a change in an external editor. Verify the reader refreshes and retains the reading position.
3. Try a missing file, a remote image and a link outside the permitted directory. Check that the
   error is recoverable and the reader grants no additional file or network access.

The [user guide](user-guide.md) describes the controls. Compare the
[core tests](../tests/MarkdownViewr.Windows.Core.Tests/) with the
[desktop tests](../tests/MarkdownViewr.Windows.UiTests/) on an idle desktop.
Keep [untrusted rendering](adr/0002-isolated-markdown-rendering.md) isolated on every new host.

## Build and distribution

Use the [development guide](../DEVELOPERS.md) for .NET 10 builds and coverage.
The [Windows shell](../src/MarkdownViewr.Windows/) hosts WebView2. The
[core](../src/MarkdownViewr.Windows.Core/) owns rendering and settings.
Verify the [Windows packages](../README.md#download-and-install) on a clean profile and by upgrading
each installed channel. Keep the application ID `markdownviewr-windows`, existing settings,
file associations and stable and development update feeds across a repository or display-name change.
