# Traceball Flutter v1 execution plan (app-store prep)

Date: 2026-12-31  
Owner: Danny (Lead)

## Locked constraints

- Anonymous/free-to-play first (no login gate)
- Server-authoritative gameplay preserved
- Existing web/PWA behavior unchanged

## Stage 1 — Deep-link board open

### Prep-before-code

- Accept board opens from share links and custom app links.
- Keep fallback manual board-code entry unchanged.
- Support these link shapes:
  - `https://traceball-arena-production.up.railway.app/?board=<CODE>`
  - `https://traceball-arena-production.up.railway.app/room/<CODE>`
  - `traceball://board/<CODE>`

### Exit checks

- Link opens straight into board flow.
- Invalid links fail safely (no crash).

## Stage 2 — Push-readiness skeleton + local UX hooks

### Prep-before-code

- No remote push provider in v1.
- Add opt-in settings that map cleanly to future push payload types:
  - turn-ready alerts
  - board activity alerts
- Add local in-app hooks so UX can be validated now.

### Exit checks

- Preferences persist across launches.
- Local hooks surface meaningful board/turn events.

## Stage 3 — App-store readiness essentials

### Prep-before-code

- Add platform deep-link metadata (Android + iOS scheme setup).
- Add release preparation runbook with exact iOS/Android commands.
- Keep production endpoint default but document local overrides.

### Exit checks

- Flutter analyze/test passes.
- Release prep docs are actionable by QA/release owner.

## Stage 4 — Gameplay UX/resilience polish

### Prep-before-code

- Add clear leave/forfeit confirmation.
- Improve reconnect/match-state clarity.
- Keep controls focused on relevant role (player vs watcher).

### Exit checks

- No regressions in waiting-list/watcher semantics.
- Reconnect and disconnection states are visible and understandable.
