# iOS renderer

The [desktop C entry point](../../core/mdv.h) and Markdown engine compile unchanged.
Separate [mobile build settings](Renderer.csproj) keep iOS packs out of desktop builds.

## Build and test

On a Mac with Xcode and the pinned .NET SDK, run this from the root in bash.
Use space-free temporary and NuGet cache paths. The SDK downloads the 10.0.16 compiler
and runtime packs separately from the NuGet project lock. Use `MdvTarget` to keep the
referenced project's runtime identifiers unchanged.

```bash
(
   for rid in ios-arm64 iossimulator-arm64; do
      dotnet publish ios/Renderer -c Release -p:RestoreLockedMode=true -p:MdvTarget="$rid" -o "artifacts/$rid" || exit 1
      library="artifacts/$rid/libMarkdownViewr2Native.dylib"
      xcrun vtool -show-build "$library" || exit 1
      xcrun nm -gU "$library" | grep _mdv_render_v1 || exit 1
   done
)
```

Check the device and simulator platform labels. Both builds use Arm64. Wrap the matching
dylib in a framework with the correct install name and embed it for the app's lifetime.
Verify [Trip.md](../../shared/Trip.md) in each app. See [test status](../../docs/platforms.md).
