# MarkdownViewr2 for Linux

Read a local UTF-8 file in a Qt 6 window. Press Ctrl+O to open a document. Ctrl+F focuses
search. Return or F3 finds the next match in the active tab, wrapping at the end.
A failed search keeps your place and selection. Switch between Reader and Source with
Alt+R and Alt+S. Neither tab edits the file.
Use [mdv](../cli/README.md) for pipes or keyboard-only terminal reading.

## Build and check

The preview targets Debian 13 x64 with the repository's .NET 10 SDK, GCC 14, CMake 3.31,
Ninja, pkg-config, clang-tidy 19 and the Qt 6.8.2 development packages. With these tools
on your path, build the [native renderer](../core/README.md), then run from the repository root.

```bash
(cd linux && cmake --workflow --preset ci)
artifacts/linux/MarkdownViewr2 shared/Trip.md
```

The CMake workflow builds an optimized app and a separate instrumented shell for CTest.
The test runs Qt offscreen, opens the [shared trip checklist](../shared/Trip.md), searches
both tabs and tries a special file. It checks the F3 binding, empty files, malformed UTF-8
and the size limit. It saves a screenshot to `artifacts/linux/reader.png`.
Keep the executable and its renderer library together. There is no distribution package or updater yet.

## Rendering

The Qt executable links the [versioned C interface](../core/mdv.h) in process.
The host checks the opened file descriptor and reads a regular file once. It accepts up
to 48 MiB of UTF-8 and 16 Mi UTF-16 code units. The
[native reader](../core/README.md#host-contract) displays embedded HTML as
text. A worker calls the existing
[Markdown renderer](../src/MarkdownViewr.Windows.Core/Documents/MarkdownRenderer.cs)
and copies the sanitized result before the callback returns. The UI updates only after
a successful read. Large documents with many paragraphs can take tens of seconds
to open. The previous document stays visible while the worker reads the new file. Laying
out a large table can briefly pause the window. Open is disabled during loading, and
closing the window waits for the render to finish.

Reader shows image descriptions, link labels and task state. It does not follow links,
load images or execute scripts. Source displays literal text. This preview has no live
reload, heading sidebar, printing, layout parity or desktop integration yet.

## Licenses

The app uses the distribution's unmodified Qt Core, Gui, Widgets and Concurrent shared
libraries under LGPL-3.0. They remain replaceable independently of the app. See the
[Qt licensing guide](https://doc.qt.io/qt-6/licensing.html) and Debian's installed
copyright files for the terms. Keep the license notices and source availability with
any distribution. Report problems in [Gitea](https://git.kof22.com/KofTwentyTwo/MarkdownViewr.Windows/issues).
