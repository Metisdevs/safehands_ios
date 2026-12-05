# Safe Hands for iOS

A SwiftUI iOS shell for the Safe Hands Driver PWA. The app presents the production driver workspace inside `WKWebView`, so sign-in, trips, vehicle information, profile, and other driver workflows stay in sync with the web app.

## Open and install on your iPhone

1. Open `Safe Hands.xcodeproj` in Xcode 26 or newer.
2. Select the **Safe Hands** scheme and an iPhone simulator or your connected iPhone.
3. For a physical device, select your Apple developer team under **Signing & Capabilities**. Xcode will provision the app for that device.
4. Press **Run**. On iPhone, trust the developer profile if iOS asks.

The app currently opens `https://main.dc4k0gwwrmmjf.amplifyapp.com/driver-app`. It requires an internet connection and a valid driver account. It does not bundle or store backend credentials.

## Project structure

- `Safe Hands/Safe_HandsApp.swift` — app entry point.
- `Safe Hands/ContentView.swift` — SwiftUI shell, network state, loading/error states, and the hosted driver PWA.
- `Safe Hands/Assets.xcassets` — app icon and accent color assets.

To point the app to another environment, update `SafeHandsConfiguration.startURL` in `ContentView.swift`. For distribution outside development installs, configure the app’s signing and provisioning in Xcode.
