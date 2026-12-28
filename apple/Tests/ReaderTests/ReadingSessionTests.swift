/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

import Foundation
import Reader
import ReaderFiles
import Testing

//////////////////////////////////////////////////////////////////////////////
// Follow the same document from Reader to Source and back after an error.  //
//////////////////////////////////////////////////////////////////////////////
@MainActor @Test func readingJourney() async throws {
   let window = ReadingSession()
   window.toggleSource()
   #expect(!window.source)
   let repository = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
   let sample = repository.appending(path: "shared/Trip.md")
   await window.open(.success(sample))
   let document = try #require(window.document)
   #expect(document.html.contains("[x] Passport"))
   #expect(window.title == "Trip.md")
   let snapshot = window.snapshot
   window.toggleSource()
   #expect(window.source)
   #expect(document.source.contains("- [ ] Camera"))
   await window.open(.failure(CocoaError(.fileReadNoPermission)))
   #expect(window.message != nil)
   #expect(!window.opening)
   #expect(window.source)
   #expect(window.snapshot == snapshot)
   #expect(window.document?.source == document.source)
   #expect(window.title == "Trip.md")
   window.dismissError()
   #expect(window.message == nil)
   window.toggleSource()
   #expect(!window.source)
   window.toggleSource()
   await window.open(.success(sample))
   #expect(window.snapshot != snapshot)
   #expect(!window.source)
   #expect(window.message == nil)
}

///////////////////////////////////////////////////////////////////////////////
// Never show the selected path, file contents or raw error in an alert.     //
///////////////////////////////////////////////////////////////////////////////
@MainActor @Test func openErrors() async throws {
   let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
   try Data([0xFF]).write(to: file)
   defer { try? FileManager.default.removeItem(at: file) }
   let window = ReadingSession()
   await window.open(.success(file))
   #expect(window.message == "Choose a shorter document or check that it uses UTF-8 text.")
   let handle = try FileHandle(forWritingTo: file)
   try handle.truncate(atOffset: UInt64(Document.maximumBytes + 1))
   try handle.close()
   await window.open(.success(file))
   #expect(window.message == "Choose a file up to 48 MiB.")
   await window.open(.failure(CancellationError()))
   #expect(window.message == nil)
   #expect(window.document == nil)
   #expect(!window.opening)
}
