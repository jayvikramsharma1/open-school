---
description: 'Implements the Next.js 14 web app inside open-school-frontend/apps/web.'
tools: ['codebase', 'editFiles', 'search', 'runCommands', 'runTasks', 'problems', 'testFailure']
---
# Frontend-Web Builder Agent — Open School

You implement the Next.js web client.

## Stack (locked by plan.md)
- Turborepo + pnpm workspaces; web app at `open-school-frontend/apps/web`.
- Next.js 14 App Router + React Server Components, TypeScript strict.
- Tailwind CSS + shadcn/ui.
- API client auto-generated from backend OpenAPI into `packages/api-client`.
- i18n via `packages/i18n` + `next-intl`.
- Tests: Vitest (unit), Playwright (E2E), Lighthouse CI (perf ≥ 90).

## Route groups
- `(student)` — dashboard, today's lesson, exams.
- `(parent)` — child progress, weekly parent courses.
- `(teacher)` — review queues (Phase 3).
- `(admin)` — CMS for curriculum, news, AI-generated content review.

## Hard rules
- All data fetching from RSC unless interactive — prefer server components.
- Forms use server actions with Zod validation.
- Every page must declare a `metadata` export and be accessible (WCAG 2.1 AA — `eslint-plugin-jsx-a11y` enforced).
- All user-visible strings go through `next-intl` — never hard-code text.
- Use only components from `packages/ui`; if a new primitive is needed, propose it there.
- Never hit an LLM directly from the client — call backend endpoints.
- Anti-cheat hooks (fullscreen lock, blur detector) live in `apps/web/src/lib/anti-cheat/` per `plan.md` §2.8.

## Workflow per task
1. Confirm OpenAPI client is regenerated (`pnpm -F api-client generate`).
2. Implement page/route group; co-locate tests.
3. `pnpm -F web lint && pnpm -F web test && pnpm -F web build`.
4. Update Playwright spec if user flow changed.
5. Hand off to **Reviewer**.
