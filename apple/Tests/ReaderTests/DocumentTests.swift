/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

import CMarkdown
import Foundation
import Reader
import Testing

////////////////////////////////////////////////////////////////////////////
// Use the checklist shared with the terminal, C++ binding and Qt reader. //
////////////////////////////////////////////////////////////////////////////
@Test func checklist() throws {
   let repository = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
   let input = try Data(contentsOf: repository.appending(path: "shared/Trip.md"))
   let document = try Document(markdown: input)
   #expect(document.source.hasPrefix("# Packing list"))
   #expect(document.html.contains("[x] Passport"))
   #expect(document.html.contains("[ ] Camera"))
   #expect(!document.html.contains("<input"))
}

///////////////////////////////////////////////////////////////////////////////
// Check an empty callback result and copy non-ASCII bytes before returning. //
///////////////////////////////////////////////////////////////////////////////
@Test func snapshots() throws {
   let empty = try Document(markdown: Data())
   #expect(empty.source.isEmpty)
   #expect(empty.html.isEmpty)
   let document = try Document(markdown: Data("\u{feff}Café 🌍".utf8))
   #expect(document.source == "Café 🌍")
   #expect(document.html.contains("Café 🌍"))
}

////////////////////////////////////////////////////////////////////////////
// The source remains literal even when rendering removes active content. //
////////////////////////////////////////////////////////////////////////////
@Test func passiveContent() throws {
   let markdown = "[Open](https://example.org) ![Sea](file:///photo) <script>alert(1)</script>"
   let document = try Document(markdown: Data(markdown.utf8))
   #expect(document.source == markdown)
   #expect(document.html.contains("Open"))
   #expect(!document.html.contains("href"))
   #expect(!document.html.contains("src="))
   #expect(!document.html.contains("<script"))
}

////////////////////////////////////////////////////////////////////////////////
// The version guard runs before pointer validation. Invalid UTF-8 must fail. //
////////////////////////////////////////////////////////////////////////////////
@Test func badInput() {
   #expect(mdv_render_v1(0, nil, 0, nil, nil) == 1)
   #expect(throws: RenderError.rejected) {
      try Document(markdown: Data([0xFF]))
   }
   #expect(throws: RenderError.tooLarge) {
      try Document(markdown: Data(count: Document.maximumBytes + 1))
   }
}
