# MarkdownViewr2 Swift reader

The Swift package shares a read-only document between Apple clients. It accepts bytes from
the host and calls the [native renderer](../core/README.md) through [mdv.h](../core/mdv.h).
It contains no file picker, shell or editor. All four tests passed on Linux x64 and on
macOS 27.2.1 Arm64 using Xcode 27.3. The Mac test binary targets macOS 14 and its renderer
library targets macOS 12. Neither was tested on those older systems. The package declares
iOS 17 for development. An iOS renderer build and device tests remain pending.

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
Unicode, empty input and passive rendering.

## Host responsibilities

Read only a file selected by the user and enforce `Document.maximumBytes` while reading.
Pass the bytes to `try Document(markdown: bytes)` off the main actor. Observe the
[native size and stack limits](../core/README.md#host-contract). The callback
copies HTML before returning. Raw HTML stays literal. Source excludes a leading UTF-8 byte order mark. Present
source literally. Disable navigation, scripting and resource loading in the HTML view.
The package never requests file or network access. See the [platform guide](../docs/platforms.md).
