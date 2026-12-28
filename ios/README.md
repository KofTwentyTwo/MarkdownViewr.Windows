# MarkdownViewr2 for iPhone and iPad

The iOS 17 preview uses the same [SwiftUI screen](../apple/Viewer/ReadingWindow.swift) as
the Mac app. Use **Open File** to select a downloaded text or Markdown document. The
reader keeps the original unchanged. Tap the code icon to see Source and the book to return.
With a hardware keyboard, use **Command-O** and **Command-U**. There is no shell.

## Build and test

On an Apple silicon Mac use bash 5, Xcode 27.3, Swift 6.4.4 and .NET 10.0.405.
Follow the [renderer setup](Renderer/README.md). Run from the repository root.

```bash
./apple/build.sh iphonesimulator
./apple/build.sh iphoneos
```

The script keeps framework build outputs separate from the standalone renderer because
the two libraries use different install names. Each build creates a development bundle under `artifacts/apple` and prints its path.
The embedded ReaderNative framework must match the selected SDK. These builds have no
distribution signature or provisioning profile. A device build requires release-runner
signing before physical device testing.

Use **Read Sample** to open [Trip.md](../shared/Trip.md). Check that Passport is marked
and Camera is not. Toggle Source twice. Open a file from Files, cancel the next picker
and verify the current document stays open. Repeat with VoiceOver and large text.

## Limits

The linked .NET runtime imports `statfs` and `fstatfs`. Verify actual disk-space API use
and any required privacy declarations before signing a distribution build.

This preview has no editing, live reload, Shortcuts integration or App Store package.
Large files can slow down Source layout on the main thread. Web content cannot run scripts or follow links. Images appear as alternative text.
See [platforms](../docs/platforms.md) for verified builds and remaining checks.
