# Navi Apex — migration to Kite Maps

## Goal
Replace the legacy SwiftUI/MapKit navigation implementation with the actual Kite Maps Kotlin Multiplatform shared app and routing engine, while keeping Navi Apex's existing iOS identity.

## Pinned upstream
- Repository: https://github.com/MatteoFX1/kite-maps
- Pinned commit: `66f1ebfd20dd94f66d33acad3be43c82226365b2`
- Integration: `KiteUpstream` Git submodule. Update deliberately, not implicitly, so builds remain reproducible.

## iOS identity — do not change
- App bundle identifier: `app.vela.ios`
- Widget bundle identifier: `app.vela.ios.widgets`
- Display name: `Navi Apex`
- Keep existing app-group/keychain entitlements and signing configuration when integrating the upstream wrapper.

## Keep from Navi Apex
1. Waze-related user preferences and any Navi-only report/history data that are not already represented by Kite.
2. Fuel-price feature (Tankerkönig) and its key/settings, stored securely on-device as before.
3. Navi Apex visual identity and Polish localization/voice guidance.
4. Existing user preferences and saved places where a safe schema migration is possible.

## Reuse from Kite instead of duplicating
- Map rendering, location tracking, route calculation, rerouting and turn-by-turn navigation.
- Existing Kite Waze/camera features where they match the required behavior. Extend them only for missing Navi-specific behavior.
- Existing Kite preference store and settings for the corresponding features.

## Migration rules
- Never clear or overwrite the legacy `UserDefaults` domain during migration.
- Import values once, idempotently, into Kite's `PrefStore("settings")` (which uses the iOS app's UserDefaults-backed store); only mark migration complete after successful conversion.
- Preserve the original value when a destination setting is not supported or conversion fails.
- Keep German camera-warning restrictions enforced by the engine; do not enable legally restricted warnings just to match old defaults.
- Keep the upstream GPL-3.0 notices and make the corresponding modified source available under GPL-3.0.

## Work sequence
1. Pin Kite upstream and make the iOS project build its `KiteShared.xcframework` from the pinned source.
2. Replace the old app entry point with Kite's shared iOS wrapper, preserving Navi bundle IDs, widget identity, URL handling and lifecycle hooks.
3. Add a one-time legacy settings/data migration bridge.
4. Integrate the existing Tankerkönig fuel-price experience and Navi-specific Waze extensions into Kite's shared model without running parallel map/navigation engines.
5. Apply Navi Apex branding and Polish strings/voice guidance.
6. Run simulator tests and a device Release build; publish an IPA only after the workflow passes.

## Status
This branch starts the reproducible upstream integration. The app-wrapper, preference bridge and feature integrations are intentionally not declared complete until they compile and pass tests.
