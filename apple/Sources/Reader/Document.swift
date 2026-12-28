/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

import CMarkdown
import Foundation

/////////////////////////////////////////////////////////////////////////////////
// Keep the source and rendered view together for a single read-only snapshot. //
/////////////////////////////////////////////////////////////////////////////////
public struct Document: Sendable {
   public let source: String
   public let html: String
   public static let maximumBytes = 50_331_648

   ////////////////////////////////////////////////////////////////////////////
   // The renderer checks UTF-8 before the source is used. A sentinel keeps  //
   // the input address valid for empty files without changing their length. //
   ////////////////////////////////////////////////////////////////////////////
   public init(markdown: Data) throws {
      guard markdown.count <= Self.maximumBytes else {
         throw RenderError.tooLarge
      }
      let input = markdown.isEmpty ? Data([0]) : markdown
      var rendered: String?
      let result = input.withUnsafeBytes { bytes in
         withUnsafeMutablePointer(to: &rendered) { output in
            mdv_render_v1(1, bytes.bindMemory(to: UInt8.self).baseAddress, Int32(markdown.count), output) { context, address, count in
               guard let context, count >= 0, count == 0 || address != nil else {
                  return 1
               }
               let buffer = UnsafeBufferPointer(start: address, count: Int(count))
               context.assumingMemoryBound(to: String?.self).pointee = String(bytes: buffer, encoding: .utf8)
               return 0
            }
         }
      }
      guard result == 0, let rendered else {
         throw RenderError.rejected
      }
      html = rendered
      let preamble = "\u{feff}".utf8
      let content = markdown.dropFirst(markdown.starts(with: preamble) ? preamble.count : 0)
      guard let text = String(bytes: content, encoding: .utf8) else {
         throw RenderError.rejected
      }
      source = text
   }
}
