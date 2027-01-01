# Traceball Flutter app-store submission checklist (candidate v1)

Use this as the repo-controlled gate before store portal submission.

## 1) Product scope truthfulness

- [ ] In-app notification copy says native push is coming soon / disabled today.
- [ ] No in-app copy implies remote push is already active.
- [ ] Leave action warns that active-opponent leave can forfeit.
- [ ] Anonymous/no-login flow remains unchanged.

## 2) Android release signing

- [ ] `android/keystore.properties` exists only locally/CI secret store (not in git).
- [ ] Real upload keystore configured for store artifact builds.
- [ ] CI/release path enforces strict signing (no debug-sign fallback).
- [ ] `flutter build appbundle --release` produces `app-release.aab`.

## 3) iOS signing

- [ ] Xcode team/profile/capabilities validated.
- [ ] `flutter build ios --release --no-codesign` passes in CI/dev prep.
- [ ] Archive flow validated in Xcode before TestFlight upload.

## 4) Listing readiness artifacts

- [ ] `docs/privacy_policy_placeholder.md` filled and published at final URL.
- [ ] `docs/support_placeholder.md` filled and mapped to support URL/email.
- [ ] Store listing text/screenshots prepared and reviewed.

## 5) Validation evidence snapshot

- [ ] `flutter analyze` pass
- [ ] `flutter test` pass
- [ ] `flutter build appbundle --release` pass
- [ ] `flutter build ios --release --no-codesign` pass
