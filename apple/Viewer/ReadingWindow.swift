/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

import Reader
import ReaderFiles
import SwiftUI
import UniformTypeIdentifiers

/////////////////////////////////////////////////////////////////////////////////
// Each window keeps the last readable document if a new selection fails.      //
/////////////////////////////////////////////////////////////////////////////////
struct ReadingWindow: View {
   @State private var picker = false
   @State private var session: ReadingSession

   ////////////////////////////////////////////////////////////////////////////
   // Keep the same session as the window moves between Reader and Source.   //
   ////////////////////////////////////////////////////////////////////////////
   init(session: ReadingSession = ReadingSession()) {
      _session = State(initialValue: session)
   }

   ///////////////////////////////////////////////////////////////////////////////
   // Keep the same controls available from touch, pointer and keyboard.        //
   ///////////////////////////////////////////////////////////////////////////////
   var body: some View {
      NavigationStack {
         Group {
            if let document = session.document {
               if session.source {
                  ScrollView {
                     Text(verbatim: document.source)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                  }
                  .id(session.snapshot)
               }
               else {
                  ReadingPage(html: document.html).id(session.snapshot)
               }
            }
            else {
               ContentUnavailableView {
                  Label("Read Markdown", systemImage: "doc.richtext")
               } description: {
                  Text("Choose a Markdown or text file. Your original stays unchanged.")
               } actions: {
                  Button("Open File…") { picker = true }
                     .buttonStyle(.borderedProminent)
                     .disabled(session.opening)
                  if let example = Bundle.main.url(forResource: "Trip", withExtension: "md") {
                     Button("Read Sample") { Task { await session.open(.success(example)) } }
                        .disabled(session.opening)
                  }
               }
            }
         }
         .navigationTitle(Text(verbatim: session.title))
         .toolbar {
            ToolbarItemGroup {
               Button("Open File…", systemImage: "folder") { picker = true }
                  .keyboardShortcut("o")
                  .disabled(session.opening)
               Button(session.source ? "Show Reader" : "Show Source", systemImage: session.source ? "book" : "chevron.left.forwardslash.chevron.right") {
                  session.toggleSource()
               }
               .keyboardShortcut("u")
               .disabled(session.document == nil)
            }
         }
         .overlay {
            if session.opening {
               ProgressView("Opening…").padding().background(.regularMaterial, in: .capsule)
            }
         }
      }
      .fileImporter(isPresented: $picker, allowedContentTypes: [.data]) { selection in
         Task { await session.open(selection) }
      }
      .alert("Couldn’t open file", isPresented: Binding(get: { session.message != nil }, set: { if !$0 { session.dismissError() } })) {
         Button("OK", role: .cancel) {}
      } message: {
         Text(session.message ?? "")
      }
   }
}
