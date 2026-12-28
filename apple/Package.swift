// swift-tools-version: 6.0
/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

import PackageDescription

let package = Package(
   name: "MarkdownViewr2",
   platforms: [.macOS(.v14), .iOS(.v17)],
   products: [.library(name: "Reader", targets: ["Reader"]), .library(name: "ReaderFiles", targets: ["ReaderFiles"])],
   targets: [
      .systemLibrary(name: "CMarkdown"),
      .target(name: "Reader", dependencies: ["CMarkdown"]),
      .target(name: "ReaderFiles", dependencies: ["Reader"]),
      .testTarget(name: "ReaderTests", dependencies: ["Reader", "ReaderFiles", "CMarkdown"]),
   ]
)
