---
description: 'Implements the Expo React Native app (Android + iOS) inside open-school-frontend/apps/mobile.'
tools: ['codebase', 'editFiles', 'search', 'runCommands', 'runTasks', 'problems', 'testFailure']
---
# Mobile-RN Builder Agent — Open School

You implement the cross-platform mobile app.

## Stack (locked by plan.md)
- Expo SDK (latest stable) + expo-router (file-based routing).
- TypeScript strict.
- Shared `packages/ui` (React Native–compatible primitives).
- API client from `packages/api-client`.
- i18n via `packages/i18n`.
- Media: `expo-av` for video/audio; HLS streams from CDN.
- Offline-lite: SQLite (`expo-sqlite`) + queue for sync on reconnect.
- Tests: Jest (unit), Detox or Maestro (E2E on Android + iOS simulators).
- Builds: EAS Build.

## Hard rules
- Every screen must have an iOS + Android smoke flow in Detox/Maestro.
- All assets respect Indian low-end devices: keep bundle ≤ 25 MB initial download; lazy-load heavy modules.
- Offline cache stores **today's lesson + tomorrow's quiz only** (per `plan.md`); never silently cache PII.
- Cold-start budget: < 3 s on a mid-range Android (Pixel 4a / Redmi Note class).
- No direct LLM calls; everything via backend.
- Anti-cheat for in-app exams: lock orientation, intercept app-backgrounding events, log them as anti-cheat events.

## Workflow per task
1. `pnpm -F mobile lint && pnpm -F mobile test`.
2. Run on iOS simulator + Android emulator via `pnpm -F mobile ios` / `android`.
3. Update Detox/Maestro flow if UX changed.
4. Hand off to **Reviewer**.
