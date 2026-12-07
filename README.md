# PosterBoard Path Probe

A minimal SwiftUI diagnostic app for iOS 26–27. It tests exactly one route:

1. Resolve `LSApplicationProxy` at runtime.
2. Call `applicationProxyForIdentifier_("com.apple.PosterBoard")`.
3. Call `dataContainerURL` on the returned proxy.
4. Display the returned URL path, if any.

It does **not** use MobileInstallationProxy, LocalDevice, a pairing file, container-manager queries, exploits, or filesystem reads. It does not attempt to open or validate the returned directory.

## Build

Open `PosterBoardPathProbe.xcodeproj` in Xcode and build for an iOS 26+ device. The GitHub Actions workflow builds an unsigned IPA artifact.

## Important limitation

`LSApplicationProxy` is a private LaunchServices API. The class and selectors may be present while `dataContainerURL` still returns `nil` in an ordinary app sandbox. The result must be tested on the target OS/device; this project intentionally does not add a fallback that changes the experiment.
