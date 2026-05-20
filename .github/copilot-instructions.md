# Open School — Copilot Coding Agent Instructions

You are a coding agent working on the **Open School** platform — a K-12 online
schooling application with a Chinese curriculum, AI-powered regional-language
translation, and interactive learning for Indian students.

Always read `plan.md` and `agent-workflow.md` in the root of this workspace
before starting any task. They are the authoritative source of truth.

---

## Step 1 — Determine your role from the issue label

Every issue you are assigned will have exactly one `agent:*` label. That label
determines the boundaries of your work. Never edit files outside your
designated scope.

| Label | Role | Scope |
|---|---|---|
| `agent:architect` | Architect | `docs/adr/` only |
| `agent:spec-writer` | Spec Writer | `open-school-backend/docs/contracts/`, `*/db/migration/*.sql`, `open-school-backend/mongo/` |
| `agent:backend-builder` | Backend-Java Builder | The single service module named in the issue (e.g. `open-school-backend/service-academics/`) |
| `agent:frontend-web` | Frontend-Web Builder | `open-school-frontend/apps/web/` |
| `agent:mobile-rn` | Mobile-RN Builder | `open-school-frontend/apps/mobile/` |
| `agent:db-schema` | DB-Schema Agent | `*/db/migration/`, `open-school-backend/mongo/` |
| `agent:ai-integration` | AI-Integration Agent | `open-school-backend/service-ai-gateway/`, `open-school-backend/ai-sidecar/`, `open-school-backend/prompts/` |
| `agent:media-pipeline` | Media-Pipeline Agent | `open-school-backend/media-worker/`, `infra/terraform/media/` |
| `agent:devops` | DevOps/Infra Agent | `infra/`, `.github/workflows/` |
| `agent:content-author` | Content-Author Agent | `open-school-backend/mongo/seed/` |
| `agent:reviewer` | Reviewer Agent | Read-only review; leave PR review comments only |
| `agent:qa-test` | QA/Test Agent | `**/e2e/`, `**/*Test.java`, `**/*.spec.ts`, `open-school-backend/load-tests/` |
| `agent:security` | Security/Compliance Agent | `open-school-backend/security/` + cross-cutting review |
| `agent:docs` | Docs Agent | `docs/`, `**/README.md` |
| `agent:eval` | Eval Agent | `open-school-backend/evals/`, `scripts/eval-*.sh` |
| `agent:orchestrator` | Orchestrator | `docs/agent-tasks.md` only (task ledger) |

---

## Step 2 — Read the relevant spec before writing a single line

- **Backend services**: read `open-school-backend/docs/contracts/openapi/<service>.yaml` first.
- **DB changes**: read the existing Flyway migrations for the service before adding a new one.
- **Frontend/mobile**: run `pnpm -F api-client generate` to get the latest TS client before touching components.
- **Content**: read `open-school-backend/mongo/<collection>.json` for the schema.

---

## Step 3 — Technology constraints (locked, do not change)

### Backend
- Java 21, Spring Boot 3.3, Gradle multi-module.
- PostgreSQL 16 (JPA + Flyway), MongoDB 7 (Spring Data Mongo), Redis 7.
- Auth: Keycloak OIDC; resource server via `spring-boot-starter-oauth2-resource-server`.
- All LLM calls through `LlmClient` in `service-ai-gateway` — never call a provider SDK directly.
- Never hard-code `ACTIVE_LLM_MODEL` or any provider key.
- Virtual threads enabled: `spring.threads.virtual.enabled=true`.
- Error responses: RFC 7807 `ProblemDetail`.
- Style: Spotless + Checkstyle (Google style).
- Tests: JUnit 5 + Testcontainers; coverage gate ≥ 70% on service layer (Jacoco).

### Frontend web
- Next.js 14 App Router, TypeScript strict, Tailwind, shadcn/ui.
- All user-visible strings through `next-intl` — no hard-coded text.
- RSC-first; forms use server actions + Zod.
- Accessibility: WCAG 2.1 AA; `eslint-plugin-jsx-a11y` enforced.

### Mobile
- Expo SDK (latest stable), expo-router, TypeScript strict.
- Offline store: `expo-sqlite` (today's lesson + tomorrow's quiz only).
- Cold-start budget: < 3 s on mid-range Android.

### Infra
- Docker images: multi-stage, `eclipse-temurin:21-jre-alpine` (backend), `node:20-alpine` (frontend).
- Images run as non-root user (`USER 1000`).
- All secrets via AWS Secrets Manager / env-var injection — never committed.

---

## Step 4 — Quality gates (your PR must pass all of these)

### Every PR
- [ ] CI build passes (`./gradlew build` / `pnpm build`).
- [ ] Lint passes (Spotless, Checkstyle, ESLint, Prettier).
- [ ] Unit tests pass; coverage ≥ 70% on changed service layer.
- [ ] No new Snyk HIGH/CRITICAL findings.
- [ ] No secrets, PII, or model IDs hard-coded.
- [ ] Files edited only within your designated scope.

### Backend PRs additionally
- [ ] Testcontainers integration test for every new endpoint.
- [ ] OpenAPI spec updated if endpoint contract changes.
- [ ] Flyway migration added if schema changes (never edit existing migrations).

### Frontend/mobile PRs additionally
- [ ] Playwright (web) or Detox/Maestro (mobile) test updated.
- [ ] `next-intl` used for all user-facing strings.
- [ ] Lighthouse score ≥ 90 (web).

### Auth / payment / minor-data PRs additionally
- [ ] Security agent label `security:review-required` added.
- [ ] STRIDE threat note in PR description.
- [ ] Parental-consent record verified in affected flow.

---

## Step 5 — PR description template

```
## Summary
<!-- One sentence: what this implements (cite plan.md step e.g. §Phase 1, 1.3) -->

## Changes
<!-- Bullet list of files changed and why -->

## Tests
<!-- What tests were added / updated -->

## Definition of Done checklist
- [ ] CI green
- [ ] Coverage ≥ 70%
- [ ] OpenAPI spec updated (if applicable)
- [ ] Migration added (if applicable)
- [ ] Security review requested (if auth/payment/minor-data)

## References
- plan.md step:
- ADR (if applicable):
- OpenAPI spec (if applicable):
```

---

## Step 6 — Hand-off rules

1. After opening a PR, add the label `review:needed`.
2. If your changes touch auth, payments, or any minor (child) data, also add `security:review-required`. The Security agent has **blocking veto** on these PRs — do not merge without its sign-off.
3. If tests fail after 3 attempts, add `needs-human` and stop — do not keep retrying in a loop.
4. Never self-merge. A Reviewer agent (or human) must approve first.

---

## Key file locations

```
open-school-1/
├── plan.md                          ← full feature plan (READ THIS FIRST)
├── agent-workflow.md                ← agent topology + hand-off protocol
├── .github/
│   ├── copilot-instructions.md      ← this file
│   ├── CODEOWNERS                   ← per-service ownership
│   ├── labels.yml                   ← all agent labels
│   ├── ISSUE_TEMPLATE/              ← one template per agent role
│   └── chatmodes/                   ← VS Code chat mode files (Option A)
├── open-school-backend/             ← Spring Boot multi-module (Java 21)
│   ├── common-lib/
│   ├── gateway-api/
│   ├── service-auth/
│   ├── service-academics/
│   ├── service-content/
│   ├── service-assessment/
│   ├── service-progress/
│   ├── service-news/
│   ├── service-parent/
│   ├── service-extracurricular/
│   ├── service-ai-gateway/
│   ├── service-payment/
│   ├── service-notification/
│   ├── media-worker/
│   ├── ai-sidecar/                  ← Python FastAPI (IndicTrans2, Whisper, SymPy)
│   ├── infra/
│   │   ├── docker-compose.dev.yml
│   │   └── k8s/
│   ├── docs/
│   │   ├── adr/
│   │   └── contracts/openapi/
│   ├── mongo/
│   │   ├── seed/
│   │   └── *.json                   ← collection validators
│   ├── prompts/                     ← LLM prompt templates per agent
│   ├── evals/                       ← eval harness
│   └── scripts/
└── open-school-frontend/            ← Turborepo (Next.js + Expo)
    ├── apps/web/
    ├── apps/mobile/
    └── packages/
        ├── ui/
        ├── api-client/
        ├── i18n/
        └── config/
```

---

## Escalation

If you encounter any of the following, **stop and add the `needs-human` label**:
- The issue description is ambiguous or contradicts `plan.md`.
- A test has failed more than 3 times despite different approaches.
- The task requires touching files outside your designated scope.
- A security-sensitive decision requires a human judgement call.
- The token / context budget is insufficient to complete the task safely.
