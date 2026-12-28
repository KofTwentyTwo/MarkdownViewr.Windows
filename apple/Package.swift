// swift-tools-version: 6.0
/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

import PackageDescription

let package = Package(
   name: "MarkdownViewr2",
   platforms: [.macOS(.v14), .iOS(.v17)],
   products: [.library(name: "Reader", targets: ["Reader"])],
   targets: [
      .systemLibrary(name: "CMarkdown"),
      .target(name: "Reader", dependencies: ["CMarkdown"]),
      .testTarget(name: "ReaderTests", dependencies: ["Reader", "CMarkdown"]),
   ]
)
