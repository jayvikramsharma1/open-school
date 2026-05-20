# Multi-Agent / Single-Switchable-Model Workflow — Open School

Companion to `plan.md`. Defines the agents, hand-offs, and quality gates to execute the phased plan. **All agents share a single active LLM at any time**, but the model is **switchable** via one config key.

## Goals
- Parallelize independent work across specialized agents.
- Match model capability to task difficulty (cost/quality tradeoff).
- Enforce review gates so no agent merges unreviewed code.
- Maintain a single source of truth (Git repo + task board).

## Orchestration topology
Hierarchical with a shared queue:

```
                ┌──────────────────────┐
                │  Orchestrator Agent  │  (plans, dispatches, tracks)
                └──────────┬───────────┘
                           │ tasks (GitHub Issues / project board)
        ┌──────────────────┼──────────────────────────────┐
        │                  │                              │
 ┌──────▼──────┐   ┌───────▼────────┐            ┌────────▼────────┐
 │  Architect  │   │  Spec Writer   │            │ Security/Compl. │
 │  (designs)  │   │  (OpenAPI,     │            │ (threat model,  │
 └──────┬──────┘   │   schemas)     │            │  DPDP review)   │
        │          └───────┬────────┘            └─────────────────┘
        │ ADR + diagrams   │ contracts
        ▼                  ▼
 ┌───────────────────────────────────────────────────────────────┐
 │                       Builder Pool (parallel)                 │
 │  Backend-Java · Frontend-Web · Mobile-RN · DB-Schema ·        │
 │  AI-Integration · Media-Pipeline · DevOps · Content-Author    │
 └─────────────────────────────┬─────────────────────────────────┘
                               │ PRs
                               ▼
              ┌────────────────────────────────┐
              │ Reviewer + QA (mandatory gate) │
              └─────────────┬──────────────────┘
                            │ pass
                            ▼
                       merge to main
```

## Agent roster (single-LLM, swappable)

All coding/reasoning agents share **one active LLM** chosen by the operator. Specialized non-LLM services (translation, transcription, embeddings, vision-OCR) stay separate because they are not general LLMs.

| # | Agent | Responsibility | Tools |
|---|---|---|---|
| 1 | **Orchestrator** | Read plan.md, decompose into tasks, assign, track state, escalate blockers | Issue/PR APIs, project board, memory |
| 2 | **Architect** | ADRs, module boundaries, sequence diagrams, contract design | Mermaid, OpenAPI editor, repo read |
| 3 | **Spec Writer** | OpenAPI specs, JSON Schemas, Postgres DDL, Mongo schema | OpenAPI Generator, Flyway |
| 4 | **Backend-Java Builder** (×N, one per Spring module) | Implement Spring Boot service, JPA/Mongo repos, unit tests | Gradle, JUnit, Testcontainers |
| 5 | **Frontend-Web Builder** | Next.js pages, RSC, Tailwind, shadcn/ui, route groups | pnpm, Playwright |
| 6 | **Mobile-RN Builder** | Expo screens, expo-router, native modules, offline cache | EAS, Detox |
| 7 | **DB-Schema Agent** | Flyway migrations, Mongo indexes, seed data | psql, mongosh |
| 8 | **AI-Integration Agent** | LLM gateway abstraction, IndicTrans2 sidecar, Whisper pipeline, prompt templates | HF Inference, vLLM |
| 9 | **Media-Pipeline Agent** | S3 signed URLs, FFmpeg HLS transcoder worker, CDN config | FFmpeg, AWS CLI |
| 10 | **DevOps/Infra Agent** | docker-compose.dev, K8s manifests, GitHub Actions, Helm, secrets | kubectl, Terraform |
| 11 | **Content-Author Agent** | Generate Chinese-curriculum-aligned lessons, quizzes, news drafts | Prompt library, RAG over MOE syllabus index |
| 12 | **Reviewer Agent** | Code review on every PR — correctness, style, security smells | git diff, AST tools |
| 13 | **QA/Test Agent** | Write/extend Playwright + Detox + JUnit suites; run them; report | Playwright, Detox, k6 |
| 14 | **Security/Compliance Agent** | Threat model per service, ZAP scans, Snyk, DPDP audit, RBAC matrix | ZAP, Snyk, semgrep |
| 15 | **Docs Agent** | READMEs, ADRs index, API docs site, onboarding | mkdocs / Docusaurus |
| 16 | **Eval Agent** | Translation BLEU/chrF, math-solver eval, content-review SLA tracking | sacrebleu, custom evals |

**Non-LLM specialized workers** (deterministic services, not driven by the active LLM):
- **Translation Service** — IndicTrans2 (primary) + NLLB-200 (fallback) for 8 Indic languages.
- **Transcription Service** — Whisper large-v3 → WebVTT subtitles.
- **Vision/OCR Service** — Tesseract + LayoutParser for textbook scans (the active LLM is invoked only for post-OCR cleanup).
- **Embeddings Worker** — `text-embedding-3-large` (or a swappable embedding model — see below).

> Backend-Java Builder runs as **N parallel instances** — one per Spring Boot module (auth, academics, content, assessment, progress, news, parent, extracurricular, ai-gateway, payment, notification). Each instance owns one folder and one CODEOWNERS entry, but all share the same active LLM.

## Single-model, switchable strategy

### One config key drives everything
A single env var / config field controls the LLM for **all** agents:

```env
# .env / k8s ConfigMap
ACTIVE_LLM_PROVIDER=openai          # openai | anthropic | google | azure-openai | ollama | bedrock
ACTIVE_LLM_MODEL=gpt-5              # any model id the provider supports
ACTIVE_LLM_TEMPERATURE=0.2
ACTIVE_LLM_MAX_TOKENS=8192

# Optional secondary worker models (kept separate so swapping the LLM doesn't break them)
EMBEDDING_MODEL=text-embedding-3-large
TRANSLATION_MODEL=ai4bharat/indictrans2-en-indic
TRANSCRIPTION_MODEL=openai/whisper-large-v3
```

### How the switch works
- `service-ai-gateway` exposes one Java interface, `LlmClient`, with `chat(messages, params)`.
- Provider adapters (`OpenAiAdapter`, `AnthropicAdapter`, `GoogleAdapter`, `OllamaAdapter`, `BedrockAdapter`) implement it.
- A Spring `@ConfigurationProperties` bean reads `ACTIVE_LLM_*` and Spring picks the matching adapter at startup.
- Hot-swap: changing the config + a `POST /admin/llm/reload` (RBAC-gated) re-binds the bean without restart.
- All agents call only `LlmClient` — they never know which model is active.

### Prompt portability
- Prompts live in `/prompts/<agent>/*.md` as **provider-neutral chat templates** (system + user + few-shot).
- Adapter layer handles provider-specific quirks (e.g. Anthropic's `system` separation, OpenAI's `response_format`, tool-call schemas).
- A small **eval harness** runs the same golden tasks against any candidate model before switching, so you can compare quality before committing.

### Switching workflow (operator runbook)
1. Update `ACTIVE_LLM_PROVIDER` / `ACTIVE_LLM_MODEL` in staging config.
2. Run `./scripts/eval-llm.sh` — executes the agent eval suite (architect, coder, reviewer, content-author golden tasks) and prints pass-rates + cost/token.
3. If pass-rate ≥ baseline and cost OK → promote config to production via PR (config is in git).
4. Call `POST /admin/llm/reload` → new model becomes active for **all** agents simultaneously.

### Recommended candidate models (any can be the single active one)
- Frontier reasoning: `gpt-5`, `claude-opus-4.7`, `gemini-2.5-pro`.
- Balanced cost/quality: `claude-sonnet-4.5`, `gpt-5-mini`, `gemini-2.5-flash`.
- Self-hosted: `llama-3.3-70b-instruct`, `qwen-2.5-72b-instruct` via Ollama / vLLM.
- Pick one as the daily driver; the eval harness lets you re-bench any time.

## Communication & artifacts

- **Source of truth**: GitHub monorepo split into `open-school-frontend` and `open-school-backend`. Each task = 1 issue → 1 branch → 1 PR.
- **Task board**: GitHub Projects, columns *Backlog → Spec → Build → Review → QA → Done*. Orchestrator moves cards.
- **Shared memory**: `/docs/adr/` for decisions; `/docs/contracts/openapi/` for specs; `/docs/runbooks/`. Agents read these before acting.
- **Prompt library**: `/prompts/` versioned — one file per agent + per recurring task (e.g. `prompts/backend-builder/new-service.md`).
- **Trace store**: every agent call logged with `agentId, model, taskId, latency, cost, hash(input/output)` → for replay & audit.

## Hand-off protocol (Definition of Done per stage)

1. **Architect → Spec Writer**: ADR merged + sequence diagram + module boundary chart.
2. **Spec Writer → Builders**: OpenAPI YAML lints clean (`spectral`), JSON Schemas validated, DDL applies on a throwaway DB.
3. **Builder → Reviewer**: PR green on CI (build + unit + lint + security scan + coverage ≥ 70%); self-review checklist ticked.
4. **Reviewer → QA**: All review comments resolved or explicitly waived with reason.
5. **QA → Merge**: Playwright/Detox flows green; manual smoke on staging recorded.
6. **Security Agent**: blocking veto power on any PR touching auth, payments, or minor data.

## Quality gates (automated, run by Reviewer/QA agents)

- Static: Spotless, Checkstyle, ESLint, TypeScript strict, Detekt-equivalent for Kotlin (if any).
- Tests: JUnit + Testcontainers, Playwright, Detox, contract (Pact).
- Security: Snyk, Semgrep, OWASP ZAP baseline, Trivy on images.
- Performance: Lighthouse CI, k6 smoke (100 RPS) per service.
- AI: translation BLEU/chrF gate, math-solver pass-rate gate, hallucination check (LLM-judge on generated content).
- Compliance: DPDP checklist linter (custom semgrep rules for PII handling).

## Phase-to-agent activation map

| Phase | Active agents (parallel where comma-separated) |
|---|---|
| **0 — Foundations** | Architect → Spec Writer → DevOps, Backend-Java(auth), Frontend-Web(scaffold), Mobile-RN(scaffold), Reviewer |
| **1 — MVP** | Backend-Java(academics, content, payment, notification), Frontend-Web(student/admin), Mobile-RN, Media-Pipeline, DB-Schema, Content-Author(seed grade 1-3), Reviewer, QA |
| **2 — V1** | AI-Integration, Backend-Java(assessment, ai-gateway, news), Frontend-Web(interactive widgets, news feed), Mobile-RN, Translation, Transcription, Content-Author, Eval, Reviewer, QA, Security |
| **3 — V2** | Backend-Java(progress, parent, extracurricular), Frontend-Web(analytics, parent), Mobile-RN(offline), Content-Author(parent courses), QA, Security (DPDP audit), Docs |

## Cost & throughput controls

- **Token budget per task**: hard cap per agent role; Orchestrator denies tasks over budget without override.
- **Caching**: prompt + response cache (Redis) keyed by `hash(prompt, model_id)`; saves ~30–60% on repeated agent calls. Cache key includes the active model so a swap invalidates safely.
- **Batching**: Translation + Embeddings workers batch ≥ 64 items per call.
- **Spot inference**: IndicTrans2 + Whisper on spot GPU nodes (cost ↓ ~70%).
- **One model knob**: because every agent uses the same model, you can dial cost up/down globally by switching `ACTIVE_LLM_MODEL` (e.g., demo days on a frontier model, normal days on a balanced one).

## Failure & escalation

- Each agent retries with exponential backoff (max 3), then escalates to Orchestrator.
- Orchestrator escalates to **human reviewer** when: security blocker, repeated test failure (>3 attempts), spec ambiguity, or token-budget overrun.
- All escalations go to a `#escalations` channel + GitHub issue with `needs-human` label.

## Bootstrap sequence (first 10 working sessions)

1. Architect: produce `docs/adr/0001-modular-monolith.md`, `0002-polyglot-persistence.md`, `0003-ai-routing.md`.
2. Spec Writer: skeleton OpenAPI for `auth`, `academics`, `content`.
3. DevOps: `docker-compose.dev.yml` + GitHub Actions `ci.yml`.
4. Backend-Java(auth): Keycloak adapter + `/me` endpoint + Testcontainers test.
5. Frontend-Web: Next.js scaffold + auth flow + shared UI package.
6. Mobile-RN: Expo scaffold + auth.
7. DB-Schema: Flyway baseline for auth + academics; Mongo collections for content.
8. Content-Author: 5 sample DailyPlans for Grade 1 Math (seed data).
9. AI-Integration: skeleton `service-ai-gateway` with provider abstraction + 1 e2e translation call (IndicTrans2).
10. Reviewer + QA: enforce CI gates; first end-to-end Playwright run.

## Risks specific to multi-agent execution

| Risk | Mitigation |
|---|---|
| Agents introducing inconsistent patterns | Architect publishes "golden path" examples; Reviewer enforces |
| Spec drift between FE/BE | OpenAPI is single source; clients auto-generated; contract tests in CI |
| Cost runaway from LLM calls | Per-task budget + caching + observability dashboard |
| Hallucinated content reaching students | Mandatory human-review queue on `GeneratedContentDraft`; LLM-judge pre-screen |
| Translation quality regressions | BLEU/chrF gates + back-translation sanity + native speaker spot checks |
| Security overlooked due to speed | Security Agent has blocking veto on auth/payment/minor-data PRs |
| Multiple builders editing same file | CODEOWNERS per service; Orchestrator never assigns overlapping tasks |
| Model swap silently degrades quality | Eval harness must pass before promotion; CI gate compares pass-rate vs baseline; rollback by reverting one config commit |
| Single model = single point of failure | Provider-neutral adapters + on-call runbook to switch provider in < 5 min; cache absorbs short outages |
