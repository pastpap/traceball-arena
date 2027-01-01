# Traceball Flutter

First anonymous Flutter slice for Traceball Arena. This app is isolated from
the existing Elm + JavaScript PWA and uses the server's current public
REST/WebSocket contract. It intentionally contains no login or account gating.

## Run

Prerequisites: Flutter 3.50+ and an Android/iOS target.

```bash
cd mobile/traceball_flutter
flutter pub get
flutter run
```

The app defaults to:

```text
https://traceball-arena-production.up.railway.app
```

To point it at a local Node server:

```bash
# iOS simulator (with the Node app running on port 3000)
flutter run \
  --dart-define=TRACEBALL_BASE_URL=http://127.0.0.1:3000

# Android emulator (host machine alias)
flutter run \
  --dart-define=TRACEBALL_BASE_URL=http://10.0.2.2:3000
```

Start that server from the repository root with:

```bash
npm install
npm run dev
```

For a physical phone, use the development machine's LAN address and ensure the
phone and computer are on the same network.

## Playable now

- Create an anonymous public board.
- Start a local same-device game from Home (no socket, no board code, no auth).
- Copy/share its board code or web invite URL.
- Enter another device's board code.
- Browse active public boards from a discovery list and open/watch directly.
- Automatically claim the only open seat.
- Choose Blue/Red when both seats on an existing board are vacant.
- Watch a full board passively without joining the waiting list.
- Explicitly join/leave the waiting list when a board is full.
- Tap highlighted legal moves during your turn.
- Get lightweight move impact feedback (particles/rings for moves, bounces,
  and goals) on the board renderer.
- Pause/resume (turn-owner gated by the server), start the next round, and
  explicitly leave.
- Reconnect with a locally persisted anonymous client ID.
- Keep board state visible through transient reconnects and app foreground/
  background transitions.
- Open boards from native deep links:
  - `https://traceball-arena-production.up.railway.app/?board=<CODE>`
  - `https://traceball-arena-production.up.railway.app/room/<CODE>`
  - `traceball://board/<CODE>`
- Notification-readiness skeleton with persisted opt-ins and local in-app hooks
  for turn-ready and board-activity alerts (native push is not integrated yet).

## Known limitations / next

- Android and iOS only; no macOS, desktop, or web target generated.
- The board is a compact first renderer, not visual parity with the web client.
- No login, signup, accounts, auth tokens, or persistent player profile.
- No history/replay or remote push delivery yet (push labels are future-facing).
- Backend boards are still in memory, so a Railway service restart clears them.

## Validate

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

## Release preparation (v1)

Detailed checklist:

- `docs/v1-execution-plan.md`
- `docs/app_store_release_runbook.md`
- `docs/app_store_submission_checklist.md`
- `docs/privacy_policy_placeholder.md`
- `docs/support_placeholder.md`
