/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

import SwiftUI
import WebKit

#if os(macOS)
   typealias PlatformPage = NSViewRepresentable
#else
   typealias PlatformPage = UIViewRepresentable
#endif

/////////////////////////////////////////////////////////////////////////////////
// A new snapshot receives a fresh, nonpersistent view with no native bridge.  //
/////////////////////////////////////////////////////////////////////////////////
struct ReadingPage: PlatformPage {
   let html: String

   ////////////////////////////////////////////////////////////////////////////
   // Only the initial in-memory page may load in this view.                 //
   ////////////////////////////////////////////////////////////////////////////
   @MainActor final class Coordinator: NSObject, WKNavigationDelegate {
      private var initial = true

      //////////////////////////////////////////////////////////////////////////
      // Reject links, frames, reloads and downloads, including blank links.  //
      //////////////////////////////////////////////////////////////////////////
      func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
         guard initial, action.navigationType == .other, action.targetFrame?.isMainFrame == true,
            action.request.url?.absoluteString == "about:blank", !action.shouldPerformDownload
         else {
            return .cancel
         }
         initial = false
         return .allow
      }
   }

   ////////////////////////////////////////////////////////////////////////////
   // SwiftUI owns the navigation delegate for the lifetime of the page.     //
   ////////////////////////////////////////////////////////////////////////////
   func makeCoordinator() -> Coordinator {
      Coordinator()
   }

   ///////////////////////////////////////////////////////////////////////////
   // No base URL, network content, inline events, or document scripts.     //
   ///////////////////////////////////////////////////////////////////////////
   private func page(_ context: Context) -> WKWebView {
      let configuration = WKWebViewConfiguration()
      configuration.websiteDataStore = .nonPersistent()
      configuration.defaultWebpagePreferences.allowsContentJavaScript = false
      let view = WKWebView(frame: .zero, configuration: configuration)
      view.navigationDelegate = context.coordinator
      view.allowsLinkPreview = false
      view.loadHTMLString(
         """
         <!doctype html><html><head><meta charset="utf-8">
         <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'">
         <meta name="viewport" content="width=device-width, initial-scale=1">
         <style>
         :root { color-scheme: light dark; font: -apple-system-body; }
         body { margin: auto; max-width: 44rem; padding: 1.5rem; overflow-wrap: anywhere; line-height: 1.6; }
         h1,h2,h3 { line-height: 1.2; }
         h1 { margin-top: 0; }
         code,pre { font-family: ui-monospace, monospace; }
         pre { overflow: auto; padding: 1rem; border-radius: .5rem; background: rgba(128,128,128,.12); }
         blockquote { margin-inline: 0; padding-inline-start: 1rem; border-inline-start: .2rem solid #808080; }
         table { border-collapse: collapse; display: block; overflow-x: auto; }
         th,td { border: 1px solid #808080; padding: .4em .8em; }
         </style></head><body>\(html)</body></html>
         """, baseURL: nil)
      return view
   }

   #if os(macOS)
      //////////////////////////////////////////////////////////////////////////
      // Mount the snapshot in AppKit.                                        //
      //////////////////////////////////////////////////////////////////////////
      func makeNSView(context: Context) -> WKWebView {
         page(context)
      }

      //////////////////////////////////////////////////////////////////////////
      // Snapshot identity changes replace the view, preserving scroll here.  //
      //////////////////////////////////////////////////////////////////////////
      func updateNSView(_ view: WKWebView, context: Context) {}
   #else
      //////////////////////////////////////////////////////////////////////////
      // Mount the snapshot in UIKit.                                         //
      //////////////////////////////////////////////////////////////////////////
      func makeUIView(context: Context) -> WKWebView {
         page(context)
      }

      //////////////////////////////////////////////////////////////////////////
      // Keep the current scroll position through SwiftUI redraws.            //
      //////////////////////////////////////////////////////////////////////////
      func updateUIView(_ view: WKWebView, context: Context) {}
   #endif
}
