/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

import Foundation
import Observation
import Reader

///////////////////////////////////////////////////////////////////////////////
// Each window keeps the last good snapshot while its next file loads.       //
///////////////////////////////////////////////////////////////////////////////
@MainActor @Observable public final class ReadingSession {
   public private(set) var document: Document?
   public private(set) var title = "MarkdownViewr2"
   public private(set) var snapshot = UUID()
   public private(set) var opening = false
   public private(set) var source = false
   public private(set) var message: String?

   ///////////////////////////////////////////////////////////////////////////
   // A new window starts without a file or saved access permissions.       //
   ///////////////////////////////////////////////////////////////////////////
   public init() {}

   ////////////////////////////////////////////////////////////////////////////
   // Source and Reader always refer to the same immutable document.         //
   ////////////////////////////////////////////////////////////////////////////
   public func toggleSource() {
      guard document != nil else { return }
      source.toggle()
   }

   ////////////////////////////////////////////////////////////////////////////
   // Dismiss the alert without clearing the last readable page.             //
   ////////////////////////////////////////////////////////////////////////////
   public func dismissError() {
      message = nil
   }

   /////////////////////////////////////////////////////////////////////////////
   // Keep one worker per window and commit a new snapshot only on success.   //
   /////////////////////////////////////////////////////////////////////////////
   public func open(_ selection: Result<URL, any Error>) async {
      guard !opening else { return }
      opening = true
      message = nil
      defer { opening = false }
      do {
         let url = try selection.get()
         document = try await SelectedFile.load(url)
         snapshot = UUID()
         title = url.lastPathComponent
         source = false
      }
      catch RenderError.tooLarge {
         message = "Choose a file up to 48 MiB."
      }
      catch RenderError.rejected {
         message = "Choose a shorter document or check that it uses UTF-8 text."
      }
      catch is CancellationError {
         return
      }
      catch {
         message = "Check that the file is downloaded and readable, then choose it again."
      }
   }
}
