/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

import Foundation
import Reader

#if canImport(Darwin)
   import Darwin
#else
   import Glibc
#endif

//////////////////////////////////////////////////////////////////////////////
// Keep access to the selected file separate from the in-memory renderer.   //
//////////////////////////////////////////////////////////////////////////////
public enum SelectedFile {
   private static let stackBytes = 4_194_304
   private static let chunkBytes = 65_536

   ////////////////////////////////////////////////////////////////////////////
   // Give the native parser its own stack, even on small cooperative pools. //
   ////////////////////////////////////////////////////////////////////////////
   public static func load(_ url: URL) async throws -> Document {
      try await load { try read(url) }
   }

   /////////////////////////////////////////////////////////////////////////////
   // Skip a cancelled request and discard any result cancelled mid-read.     //
   /////////////////////////////////////////////////////////////////////////////
   static func load(_ readBytes: @escaping @Sendable () throws -> Data) async throws -> Document {
      try Task.checkCancellation()
      let document: Document = try await withCheckedThrowingContinuation { continuation in
         let worker = Thread {
            continuation.resume(with: Result { try Document(markdown: readBytes()) })
         }
         worker.stackSize = stackBytes
         worker.start()
      }
      try Task.checkCancellation()
      return document
   }

   //////////////////////////////////////////////////////////////////////////////
   // Check the open descriptor and limit each read in case the file grows.    //
   // Release the picker's access before rendering the copied bytes.           //
   //////////////////////////////////////////////////////////////////////////////
   private static func read(_ url: URL) throws -> Data {
      guard url.isFileURL, (url.host ?? "").isEmpty, !url.absoluteString.contains("%00"), url.path.hasPrefix("/") else {
         throw CocoaError(.fileReadUnsupportedScheme)
      }
      #if canImport(Darwin)
         let scoped = url.startAccessingSecurityScopedResource()
         defer {
            if scoped {
               url.stopAccessingSecurityScopedResource()
            }
         }
      #endif
      let descriptor = url.withUnsafeFileSystemRepresentation { path -> Int32 in
         guard let path else {
            return -1
         }
         return open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW | O_NOCTTY)
      }
      guard descriptor >= 0 else {
         throw CocoaError(.fileReadUnknown)
      }
      defer { close(descriptor) }
      var info = stat()
      guard fstat(descriptor, &info) == 0, info.st_mode & mode_t(S_IFMT) == mode_t(S_IFREG) else {
         throw CocoaError(.fileReadUnknown)
      }
      let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: false)
      return try read(handle, reportedSize: Int64(info.st_size))
   }

   /////////////////////////////////////////////////////////////////////////////
   // Read one probe byte beyond the limit in case the file grew after stat.  //
   /////////////////////////////////////////////////////////////////////////////
   static func read(_ handle: FileHandle, reportedSize: Int64) throws -> Data {
      guard reportedSize >= 0, reportedSize <= Document.maximumBytes else {
         throw RenderError.tooLarge
      }
      var input = Data()
      while let bytes = try handle.read(upToCount: min(chunkBytes, Document.maximumBytes - input.count + 1)), !bytes.isEmpty {
         guard bytes.count <= Document.maximumBytes - input.count else {
            throw RenderError.tooLarge
         }
         input.append(bytes)
      }
      return input
   }
}
