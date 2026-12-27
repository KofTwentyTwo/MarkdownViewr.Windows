# MarkdownViewr platforms

The current release is a read-only Windows viewer. Opening a document, searching and changing
the presentation leave the file untouched. Launching a separate editor hands control to that app.

## What works where

| Task | Windows 10 1809 or later, x64 | macOS, Linux, iPhone and iPad |
| --- | --- | --- |
| Read a file and follow saved changes | WinUI 3 window | No build in this repository |
| Search, navigate headings and inspect source | Reader and source panes | No build in this repository |
| Print or export a PDF | Print controls | No build in this repository |

Opening a path through Windows file activation launches the graphical reader. There is no
scriptable renderer, interactive terminal reader or mobile Shortcut in this release.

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
