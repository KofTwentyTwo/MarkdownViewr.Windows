# Native Markdown renderer

Use [mdv.h](mdv.h) from a native viewer to call the same
[Markdown parser and sanitizer](../src/MarkdownViewr.Windows.Core/Documents/MarkdownRenderer.cs)
as Windows and [mdv](../cli/README.md). The library uses .NET Native AOT to expose a C function
without launching a process or hosting a server. Windows and the terminal continue to call
the managed code directly.

## Build and test

The first verified target is Debian 13 x64. Use the repository's .NET 10 SDK, Clang 19, zlib
development headers, the ICU runtime, GCC 14 with C++23 support, CMake 3.31, Ninja and clang-tidy 19.
Run from the repository root.

```bash
dotnet restore core --locked-mode
dotnet publish core -c Release --no-restore -o artifacts/native
(cd tests/native && cmake --workflow --preset ci)
dotnet format core/Native.csproj --no-restore --verify-no-changes --severity warn
```

The [native test](../tests/native/renderer.cpp) links the built shared library. Compare the
[checklist](../shared/Trip.md) with `dotnet run --project cli -- --text shared/Trip.md`.
The first item reads `[x] Passport` and the second reads `[ ] Camera`. The lock includes
native compilers for Linux x64 and Mac Arm64 and x64. The [Swift package](../apple/README.md)
links this library for its tests. Mac Arm64 passed. Mac x64 remains untested. The [iOS project](../ios/Renderer/README.md) compiles the same source with mobile runtime packs.

## Host contract

Call `mdv_render_v1` with version 1, a valid, non-null buffer and its byte count.
The host owns its file permissions, input, callback and optional context. Empty input is valid.
Supply strict UTF-8 with an optional leading BOM, up to 48 MiB and 16 Mi UTF-16 code units.
The native preview shows raw HTML as text. Unclosed tags could otherwise join separate
Markdown blocks into one deeply nested tree and exhaust the caller's stack. The Markdown
pipeline still formats headings, lists, tables, emphasis and other Markdown syntax. The
[Windows reader](../README.md) and terminal continue to support sanitized authored HTML.

The size limit does not guarantee a time bound. Use a worker with at least 512 KiB of
available stack. Each call creates a renderer and calls can run independently.

The receiver runs synchronously on the calling thread. Copy the UTF-8 fragment before returning.
Neither buffer is NUL-terminated by contract. See the [header](mdv.h) for error codes.
Keep the library loaded for the life of the process. Never pass untrusted pointers, let an
exception cross this interface or treat the output as permission to execute code.
The fragment represents checkboxes and images as text and strips link destinations.
Disable external resource loads, scripting and navigation in every host.
