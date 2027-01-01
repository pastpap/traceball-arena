# Traceball Flutter v1 release runbook

## 0) Toolchain sanity

```bash
cd mobile/traceball_flutter
flutter --version
flutter doctor -v
flutter pub get
```

## 1) Quality gate (must pass)

```bash
cd mobile/traceball_flutter
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

## 2) Android release prep

1. Copy `android/keystore.properties.example` to `android/keystore.properties`
   (not committed), then fill real values:
   - `storePassword=...`
   - `keyPassword=...`
   - `keyAlias=...`
   - `storeFile=...`
2. Set version/build in `pubspec.yaml` (`version: x.y.z+build`).
3. Keep signing policy strict in CI/release automation:
   - Provide a real keystore + `keystore.properties`.
   - Do **not** rely on debug signing for store artifacts.

Local-only fallback:

- If you are validating release build mechanics without store credentials,
  debug-sign fallback is allowed locally by default.
- To force strict behavior locally as well, run with:
  `-Ptraceball.allowDebugSigningFallback=false`.

Build commands:

```bash
cd mobile/traceball_flutter
flutter clean
flutter pub get
flutter build appbundle --release
```

Output artifact:

- `build/app/outputs/bundle/release/app-release.aab`

## 3) iOS release prep

1. Open workspace in Xcode and confirm:
   - Runner signing team/profile
   - Bundle identifier
   - App icons and launch assets
2. Set `version` in `pubspec.yaml` to target app-store release.

Build commands:

```bash
cd mobile/traceball_flutter
flutter clean
flutter pub get
flutter build ios --release
```

Archive/export (Xcode preferred for TestFlight submission):

```bash
cd mobile/traceball_flutter
open ios/Runner.xcworkspace
```

Then in Xcode:
- Product → Archive
- Distribute App → App Store Connect

## 4) Deep-link verification checklist

- Tap/open `traceball://board/<CODE>` on device → board opens.
- Tap/open `https://traceball-arena-production.up.railway.app/?board=<CODE>` → board opens.
- Tap/open `https://traceball-arena-production.up.railway.app/room/<CODE>` → board opens.

## 5) Notification skeleton verification checklist

- Confirm Home and Play clearly label alerts as local-only/future push.
- Toggle turn/board alerts in Home.
- Reopen app and confirm toggles persisted.
- During gameplay, verify local snack hooks:
  - your turn transition
  - round complete transition
  - disconnected seat becomes freeable
