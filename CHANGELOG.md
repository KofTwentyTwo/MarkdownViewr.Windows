# Changelog

## Unreleased

### Added

- The [Mac](macos/README.md) and [iOS](ios/README.md) previews open Markdown in Reader or Source. Try **Read Sample** without selecting a personal file.

- The Swift reader can load a selected file in the background. The [iOS build](ios/Renderer/README.md) shares the desktop renderer.

- The [Swift package](apple/README.md) exposes Markdown source and passive HTML to Apple clients.

- The [Linux preview](linux/README.md) opens local files and searches rendered text or Markdown source.

- Native viewers can call the [renderer](core/README.md) through a versioned C interface.
  Native readers display embedded HTML as text.
- MarkdownViewr2 has a read-only [desktop terminal preview](cli/README.md). Read a local file,
  scroll with the keyboard, pipe Markdown to plain text or HTML, or print the document outline.
