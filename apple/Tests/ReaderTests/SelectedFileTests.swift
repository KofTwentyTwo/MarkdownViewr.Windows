/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

import Foundation
import Reader
import Testing

@testable import ReaderFiles

#if canImport(Darwin)
   import Darwin
#else
   import Glibc
#endif

///////////////////////////////////////////////////////////////////////////////
// Exercise the reader thread with nested input and a multibyte text file.   //
///////////////////////////////////////////////////////////////////////////////
@Test func selectedSnapshot() async throws {
   let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
   let source = String(repeating: "> ", count: 60) + "Café" + String(repeating: "🌍", count: 17_000)
   try Data(source.utf8).write(to: file)
   defer { try? FileManager.default.removeItem(at: file) }
   let document = try await SelectedFile.load(file)
   #expect(document.source == source)
   #expect(document.html.contains("Café"))
   #expect(try Data(contentsOf: file) == Data(source.utf8))
}

//////////////////////////////////////////////////////////////////////////////
// Reject missing files, directories, and symbolic links.                   //
//////////////////////////////////////////////////////////////////////////////
@Test func restrictedFiles() async throws {
   let directory = FileManager.default.temporaryDirectory
   let link = directory.appending(path: UUID().uuidString)
   await #expect(throws: CocoaError.self) { try await SelectedFile.load(link) }
   await #expect(throws: CocoaError.self) { try await SelectedFile.load(directory) }
   try FileManager.default.createSymbolicLink(at: link, withDestinationURL: URL(fileURLWithPath: #filePath))
   defer { try? FileManager.default.removeItem(at: link) }
   await #expect(throws: CocoaError.self) { try await SelectedFile.load(link) }
}

//////////////////////////////////////////////////////////////////////////////
// A sparse file over the byte limit must fail before any rendering.        //
//////////////////////////////////////////////////////////////////////////////
@Test func oversizedFile() async throws {
   let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
   try Data().write(to: file)
   defer { try? FileManager.default.removeItem(at: file) }
   let handle = try FileHandle(forWritingTo: file)
   try handle.truncate(atOffset: UInt64(Document.maximumBytes + 1))
   try handle.close()
   await #expect(throws: RenderError.tooLarge) { try await SelectedFile.load(file) }
}

//////////////////////////////////////////////////////////////////////////////
// A pipe without a writer must be rejected immediately. A rescue writer    //
// lets a regression finish with a failure instead of hanging the suite.    //
//////////////////////////////////////////////////////////////////////////////
@Test func namedPipe() async throws {
   let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
   let path = file.path
   try #require(mkfifo(path, mode_t(S_IRUSR | S_IWUSR)) == 0)
   defer { try? FileManager.default.removeItem(at: file) }
   let rescue = Task {
      try await Task.sleep(for: .seconds(5))
      Issue.record("The reader waited for a writer")
      let writer = open(path, O_WRONLY | O_NONBLOCK)
      if writer >= 0 {
         close(writer)
      }
   }
   await #expect(throws: CocoaError.self) { try await SelectedFile.load(file) }
   rescue.cancel()
   _ = await rescue.result
}

/////////////////////////////////////////////////////////////////////////////
// A cancelled task should never open the file, even if it is missing.     //
/////////////////////////////////////////////////////////////////////////////
@Test func cancelledBeforeOpening() async {
   let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
   let request = Task {
      withUnsafeCurrentTask { $0?.cancel() }
      return try await SelectedFile.load(file)
   }
   await #expect(throws: CancellationError.self) { try await request.value }
}

/////////////////////////////////////////////////////////////////////////////
// Hold the worker inside a read so cancellation precedes its return.      //
/////////////////////////////////////////////////////////////////////////////
@Test func cancelledDuringRead() async {
   let started = AsyncStream<Void>.makeStream()
   let resume = DispatchSemaphore(value: 0)
   let request = Task {
      try await SelectedFile.load {
         started.continuation.yield()
         resume.wait()
         return Data()
      }
   }
   var events = started.stream.makeAsyncIterator()
   _ = await events.next()
   request.cancel()
   resume.signal()
   await #expect(throws: CancellationError.self) { try await request.value }
}

///////////////////////////////////////////////////////////////////////////////
// Reject malformed selections before they can resolve to a readable file.   //
///////////////////////////////////////////////////////////////////////////////
@Test func invalidSelections() async throws {
   let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
   try Data().write(to: file)
   defer { try? FileManager.default.removeItem(at: file) }
   let path = file.path(percentEncoded: true)
   for address in ["https:\(path)", "file://example.org\(path)", "\(file.absoluteString)%00.md", "file:README.md"] {
      let invalid = try #require(URL(string: address))
      await #expect(throws: CocoaError(.fileReadUnsupportedScheme)) { try await SelectedFile.load(invalid) }
   }
   let empty = try await SelectedFile.load(file)
   #expect(empty.source.isEmpty)
   try Data([0xFF]).write(to: file)
   await #expect(throws: RenderError.rejected) { try await SelectedFile.load(file) }
}

//////////////////////////////////////////////////////////////////////////////
// Model a file growing by one byte after the descriptor size check.        //
//////////////////////////////////////////////////////////////////////////////
@Test func growingFile() throws {
   let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
   try Data().write(to: file)
   defer { try? FileManager.default.removeItem(at: file) }
   let limit = Int64(Document.maximumBytes)
   let handle = try FileHandle(forUpdating: file)
   defer { try? handle.close() }
   #expect(throws: RenderError.tooLarge) { try SelectedFile.read(handle, reportedSize: -1) }
   #expect(throws: RenderError.tooLarge) { try SelectedFile.read(handle, reportedSize: limit + 1) }
   try handle.truncate(atOffset: UInt64(limit))
   try handle.seek(toOffset: 0)
   #expect(try SelectedFile.read(handle, reportedSize: limit).count == Document.maximumBytes)
   try handle.truncate(atOffset: UInt64(limit + 1))
   try handle.seek(toOffset: 0)
   #expect(throws: RenderError.tooLarge) { try SelectedFile.read(handle, reportedSize: limit) }
}
