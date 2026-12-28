#!/usr/bin/env bash
################################################
# Copyright (c) 2026 James Maes (KofTwentyTwo) #
# SPDX-License-Identifier: MIT                 #
################################################

##########################################################################
# Build a development app from the shared Swift and .NET sources.        #
##########################################################################
set -euo pipefail
cd "$(dirname "$0")/.."
sdk=${1:-macosx}
case "${sdk}" in
   macosx)
      target="$(uname -m)-apple-macos14.0"
      project=core
      platform=macos
      settings=()
      ;;
   iphoneos | iphonesimulator)
      target=arm64-apple-ios17.0
      rid=ios-arm64
      if [[ ${sdk} == iphonesimulator ]]; then
         target+=-simulator
         rid=iossimulator-arm64
      fi
      project=ios/Renderer
      platform=ios
      ######################################################################
      # The standalone renderer uses a different install name. Isolate its #
      # link outputs so a cached dylib cannot enter the app framework.     #
      ######################################################################
      settings=(--artifacts-path "${PWD}/artifacts/apple/intermediates/${sdk}"
         "-p:MdvTarget=${rid}" "-p:SharedLibraryInstallName=@rpath/ReaderNative.framework/ReaderNative")
      ;;
   *)
      echo "Choose macosx, iphoneos or iphonesimulator." >&2
      exit 2
      ;;
esac

sysroot=$(xcrun --sdk "${sdk}" --show-sdk-path)
mkdir -p artifacts/apple
output=$(mktemp -d "${PWD}/artifacts/apple/${sdk}.XXXXXXXX")
app="${output}/MarkdownViewr2.app"
library=libMarkdownViewr2Native.dylib

dotnet publish "${project}" -c Release -p:RestoreLockedMode=true "${settings[@]}" -o "${output}/native"
if [[ ${platform} == macos ]]; then
   bundle="${app}/Contents"
   binary="${bundle}/MacOS/MarkdownViewr2"
   resources="${bundle}/Resources"
   rpath=@executable_path/../Frameworks
   mkdir -p "${bundle}/MacOS" "${bundle}/Frameworks" "${resources}"
   cp "${output}/native/${library}" "${bundle}/Frameworks/"
   expected="@rpath/${library}"
else
   bundle="${app}"
   binary="${bundle}/MarkdownViewr2"
   resources="${bundle}"
   rpath=@executable_path/Frameworks
   framework="${bundle}/Frameworks/ReaderNative.framework"
   mkdir -p "${framework}"
   cp "${output}/native/${library}" "${framework}/ReaderNative"
   cp ios/Renderer/Info.plist "${framework}/"
   plutil -lint "${framework}/Info.plist"
   expected=@rpath/ReaderNative.framework/ReaderNative
   if ! xcrun otool -D "${framework}/ReaderNative" | grep -Fx "${expected}"; then
      echo "Expected @rpath/ReaderNative.framework/ReaderNative. Inspect ${framework}/ReaderNative with xcrun otool -D." >&2
      exit 1
   fi
fi

cp "${platform}/Info.plist" "${bundle}/"
cp apple/PrivacyInfo.xcprivacy shared/Trip.md LICENSE THIRD-PARTY-NOTICES.md "${resources}/"
plutil -lint "${bundle}/Info.plist" "${resources}/PrivacyInfo.xcprivacy"
compiler=(xcrun --sdk "${sdk}" swiftc -sdk "${sysroot}" -target "${target}" -swift-version 6 -warnings-as-errors
   -parse-as-library -I apple/Sources/CMarkdown -I "${output}")
for module in Reader ReaderFiles; do
   "${compiler[@]}" -emit-module -emit-module-path "${output}/${module}.swiftmodule" -module-name "${module}" \
      -emit-library -static apple/Sources/"${module}"/*.swift -o "${output}/lib${module}.a"
done
"${compiler[@]}" apple/Viewer/*.swift -L "${output}" -L "${output}/native" -lReaderFiles -lReader -lMarkdownViewr2Native \
   -Xlinker -rpath -Xlinker "${rpath}" -o "${binary}"
if ! xcrun otool -L "${binary}" | awk 'NR > 1 {print $1}' | grep -Fx "${expected}"; then
   echo "Missing renderer dependency ${expected} in ${binary}" >&2
   exit 1
fi
echo "${app}"
