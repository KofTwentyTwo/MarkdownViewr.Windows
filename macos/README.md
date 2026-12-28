# MarkdownViewr2 for Mac

This development viewer uses [SwiftUI](../apple/Viewer/ReadingWindow.swift) and the
[shared native renderer](../core/README.md). It targets macOS 14. The Mac preview has
its own development identifier. It imports no settings from the earlier Mac app.

## Build and test

Use bash 5, Xcode 27.3, Swift 6.4.4 and .NET 10.0.405. Run the [package tests](../apple/README.md)
first. From the repository root run `./apple/build.sh macosx`. The last line identifies
the local app bundle. This script builds for the host architecture. The Mac development
bundle has no Developer ID signature or notarization. The [sandbox entitlements](Reader.entitlements)
are a proposal. This development build does not apply them. On the release runner,
sign a sandboxed test build and check the sample, a selected file and blocked navigation.
WebKit may show a blank page if its helper processes cannot run under the proposed
restrictions. Verify rendering before shipping. No network entitlement is requested.

Choose **Read Sample** and check the packing list. Press **Command-U** to see the Markdown
and again to return. Press **Command-O** and choose a local UTF-8 file. Selecting a missing
or oversized file should leave the last good document readable. Try the same steps with
VoiceOver and in both appearances. Use [mdv](../cli/README.md) for the terminal.

## Limits

This is a snapshot viewer. Open a file again to see edits. External links and images are
inactive. Large files can slow down Source layout on the main thread. Search, printing,
live reload, distribution and upgrade checks are still pending.
See [platforms](../docs/platforms.md) for test evidence.
