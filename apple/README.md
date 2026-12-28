# MarkdownViewr2 Swift reader

The Swift package shares a read-only document between Apple clients. It accepts bytes from
the host and calls the [native renderer](../core/README.md) through [mdv.h](../core/mdv.h).
The separate [SwiftUI viewer](Viewer/ReadingWindow.swift) owns the picker and read-only views. The Swift binding and file tests passed on Linux x64 and on
macOS 27.2.1 Arm64 using Xcode 27.3. The Mac test binary targets macOS 14 and its renderer
library targets macOS 12. Neither was tested on those older systems. The package declares
iOS 17 for development. See the [iOS renderer](../ios/Renderer/README.md) for mobile builds. Device tests remain pending.

## Apple development apps

Use [Mac](../macos/README.md) or [iPhone and iPad](../ios/README.md) build instructions.
The build script compiles the shared modules and viewer with the selected Apple SDK.
Run `swift format lint --strict --recursive Viewer` from this directory as well as the
package checks. SwiftLint uses the same line breaks for `else` and `catch` as swift-format.
The session tests exercise the shared checklist, switching between Source and Reader,
reopening a file and preserving the last good snapshot after an error.

## Build and test

Use the repository's .NET SDK, Swift 6.4.4 and SwiftLint 0.65.1. Start at the repository root.
Use the [Linux build tools](../core/README.md#build-and-test) or Xcode on Mac, and the
.NET SDK for the host architecture. The lock includes Linux x64 and Mac Arm64 and x64.
On the Mac build host, Native AOT required temporary and NuGet cache paths without spaces.

```bash
dotnet restore core --locked-mode
dotnet publish core -c Release --no-restore -o artifacts/native
cd apple
swift format lint --strict --recursive Sources Tests
swiftlint lint --strict
swift test -Xswiftc -warnings-as-errors \
   -Xlinker -L -Xlinker "$PWD/../artifacts/native" \
   -Xlinker -rpath -Xlinker "$PWD/../artifacts/native"
```

The test binary looks in the local build folder for the renderer. An installed app must
bundle its own signed library. The tests compare [Trip.md](../shared/Trip.md) with the
native and terminal examples and cover unsupported versions, invalid UTF-8, oversize input,
Unicode, empty input and passive rendering. The file tests also cover malformed URLs,
nonblocking pipe rejection, cancellation and files that grow beyond the size limit.

## Host responsibilities

Read only a file selected by the user and enforce `Document.maximumBytes` while reading.
Pass the bytes to `try Document(markdown: bytes)` off the main actor. Observe the
[native size and stack limits](../core/README.md#host-contract). The callback
copies HTML before returning. Raw HTML stays literal. Source excludes a leading UTF-8 byte order mark. Present
source literally. Disable navigation, scripting and resource loading in the HTML view.
The in-memory binding never requests file or network access.

## Opening a selected file

Pass a system picker URL to `try await SelectedFile.load(url)` in `ReaderFiles`.
The helper releases any acquired security scope before rendering. It accepts only absolute,
hostless file URLs and checks the open descriptor for a regular file. It rejects final
symlinks and oversized files. A mounted volume may still need I/O from its provider.

Limit each window to one operation. A cancelled caller discards the result when the
worker with a 4 MiB stack finishes, which can take over a minute. Too many UTF-16 code units
can cause `rejected` below the byte limit. Keep the last good document open on failure.
