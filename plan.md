# Plan: Open School — Chinese-Curriculum Online Learning Platform

## TL;DR
Build a multi-tenant K-12 online schooling platform aligned with the Chinese national curriculum, serving Indian students with regional-language AI translation. Two repos: `open-school-frontend` (Next.js web + React Native Android/iOS via shared Turborepo) and `open-school-backend` (Spring Boot 3 polyglot persistence: PostgreSQL for transactional + MongoDB for course content). AI = Cloud LLM (OpenAI/Azure OpenAI) for content generation & math/science tutoring + open-source IndicTrans2/NLLB for translation. Hybrid media (external embeds + own S3/HLS). Razorpay for payments. Phased delivery: **MVP → V1 → V2**.

---

## Architecture Overview

### Repos
- `open-school-frontend/` — Turborepo monorepo
  - `apps/web` — Next.js 14 (App Router, RSC, TypeScript, Tailwind, shadcn/ui)
  - `apps/mobile` — React Native (Expo, TypeScript) — Android + iOS
  - `packages/ui` — shared design system
  - `packages/api-client` — auto-generated TS SDK from backend OpenAPI
  - `packages/i18n` — translation hooks, locale assets
- `open-school-backend/` — Gradle multi-module Spring Boot 3
  - `service-auth` — Keycloak adapter + JWT
  - `service-academics` — classes, curriculum, syllabus, daily plan
  - `service-content` — content catalog, external content links, AI generation (MongoDB)
  - `service-assessment` — quizzes, topic tests, weekly/monthly/half-yearly/final exams, auto-grading
  - `service-progress` — student progress, results aggregation, transcripts
  - `service-news` — weekly kids newspaper publishing
  - `service-parent` — parent weekly courses & guidance
  - `service-extracurricular` — activities, evidence uploads
  - `service-ai-gateway` — LLM proxy, translation proxy, prompt templates, guardrails
  - `service-payment` — Razorpay integration, subscriptions
  - `service-notification` — email, push, SMS, in-app
  - `gateway-api` — Spring Cloud Gateway (single entry, rate limit, JWT validation)
  - `common-lib` — DTOs, exceptions, OpenAPI annotations
  - Start as **modular monolith** in MVP, split into microservices as load grows.

### Cross-cutting Infra
- **Auth**: Keycloak (realms: students, parents, teachers, admins, content-authors). OIDC + JWT.
- **Persistence**:
  - **PostgreSQL** — users, enrollments, exams, results, payments, attendance, audit
  - **MongoDB** — course material documents, news editions, AI prompt templates, generated content versions, syllabus daily-plan trees
  - **Redis** — session cache, leaderboards, OTP, rate-limit, exam timer state
  - **Elasticsearch / OpenSearch** — content search, full-text across topics, news
- **Media**: S3-compatible (AWS S3 or Cloudflare R2) + CloudFront/Cloudflare CDN; videos transcoded to HLS via MediaConvert/FFmpeg worker.
- **Search**: OpenSearch index on content + news.
- **Async**: RabbitMQ (or Kafka if scale grows) — exam grading jobs, AI generation, transcoding, notifications, news distribution.
- **Observability**: OpenTelemetry → Grafana Tempo / Loki / Prometheus; Sentry on frontend.
- **CI/CD**: GitHub Actions → Docker → Kubernetes (EKS/GKE) or simpler: Docker Compose + a single VPS in MVP.
- **Security**: OWASP Top 10, Spring Security, BCrypt/Argon2, rate limiting, RBAC, audit logs, KMS for secrets, COPPA/India DPDP-Act compliance (minors), parental consent flow.

---

## Domain Model (Key Entities)

### PostgreSQL (relational)
- `User` (role: STUDENT / PARENT / TEACHER / CONTENT_AUTHOR / ADMIN), profile, language preference (e.g., Hindi, Tamil, Bengali, Telugu, Marathi…)
- `StudentProfile` (DOB, grade, school, guardian link)
- `ParentChildLink` (parent ↔ student many-to-many)
- `ClassStandard` (grade 1–12, Chinese curriculum aligned)
- `Subject` (Chinese, Math, Physics, Chemistry, Biology, English, Social…)
- `Enrollment` (student ↔ class ↔ academic year, status, fee tier)
- `AcademicYear`, `Term`, `Week`
- `Exam` (type: TOPIC_TEST / WEEKLY / MONTHLY / HALF_YEARLY / FINAL, scheduledAt, durationMin, classId, subjectId, syllabusScope)
- `ExamAttempt` (studentId, examId, startedAt, submittedAt, score, autoGraded, antiCheatEvents)
- `Result` (per exam) + `AggregateResult` (final = avg of monthly + half-yearly + final per rule below)
- `ExtraCurricularAssignment` + `ActivityEvidence` (mediaUrl, teacherReview)
- `Payment`, `Subscription` (Razorpay)
- `Attendance` (daily login / activity completion proxy)

### MongoDB (document)
- `CurriculumDoc` per class+subject → list of `Chapter` → `Topic` → `DailyPlan[]` (day N: objectives, content blocks, interactive widgets, quiz refs, external links)
- `ContentBlock` (type: VIDEO, TEXT, IMAGE, AUDIO, INTERACTIVE_MATH, INTERACTIVE_SIM, EXTERNAL_EMBED) with source (own / YouTube / Khan / etc.) and translation map.
- `NewsEdition` (weekly): articles, infographics, age-group, language variants.
- `ParentCourse` (weekly modules for parents)
- `QuizBank` (MCQ pool with metadata: difficulty, topicId, languageVariants)
- `AIPromptTemplate` (versioned prompts for content generation, with author, review state)
- `GeneratedContentDraft` (LLM output awaiting human review)

---

## Feature-by-Feature Mapping (every requirement covered)

| # | Requirement | Implementation |
|---|---|---|
| Base | Enroll students in class/standard | `service-academics` enrollment API; admin assigns or self-signup with verification; parent-mediated for minors. |
| Base | Curriculum managed from backend per class | Admin/Content-Author console (Next.js admin app) → `service-academics` + MongoDB curriculum docs; versioned per academic year. |
| Base | Syllabus broken into day-to-day activity | `DailyPlan` document under each Topic; calendar view on student dashboard; "today's lesson" home card. |
| Base | Interactive video / text / visual / audio | `ContentBlock` polymorphic; web uses Video.js (HLS) / lottie / WebAudio; mobile uses Expo AV. |
| Base | Use external content (YouTube, Khan, etc.) | `EXTERNAL_EMBED` block with whitelisted domains + oEmbed metadata fetch + transcript fetch (for translation overlay). |
| 1 | Chinese-curriculum based | Seed curriculum docs aligned to PRC Ministry of Education standards (人教版 / 部编版); subject taxonomy & competencies modeled per official syllabus. |
| 2 | AI realtime translation in regional language | `service-ai-gateway`: IndicTrans2 (self-hosted) for IN languages + NLLB fallback; per-block translation cache in Mongo; live subtitle stream for video via Whisper transcription → translation pipeline; on-demand UI string translation via i18n + LLM fallback. |
| 3 | Weekly parent courses | `service-parent`: weekly module schedule, video + worksheet, completion tracking, parent dashboard. |
| 3 (news) | Weekly kids newspaper | `service-news`: editor (admin) composes edition w/ graphical articles, infographics, decision-making scenarios; auto-translate to student's language; publish job pushes to all enrolled kids; archive browsable. |
| 4 | Interactive math problem solving | `INTERACTIVE_MATH` block backed by step-solver (Mathpix/SymPy via Python sidecar OR LLM-with-tools); hint laddering; admin authors problem sets w/ rubric. |
| 5 | Interactive physics/bio/chem quizzes + MCQs + "selection elements" (drag-drop, hotspots) | `INTERACTIVE_SIM` block — config-driven (JSON schema) for: MCQ, multi-select, drag-drop, hotspot, simulation embed (PhET); all editable in admin CMS. |
| 6 | Course material generation via AI prompts | Admin CMS → "Generate" wizard → `service-ai-gateway` runs prompt template → creates `GeneratedContentDraft` → human reviewer approves → published to `CurriculumDoc`. |
| 7 | Free / minimal fee | Tiered subscription: FREE (full access to core), PLUS (₹X/month — adds exam analytics, AI tutor minutes, downloadable PDFs). Razorpay subscription + UPI autopay. |
| 8 | Test after each topic | On `Topic` completion event → unlock `TOPIC_TEST` exam (auto from QuizBank by topicId); attempt logged. |
| 9 | Mandatory weekly tests + auto results + tracking | Cron schedules `WEEKLY` exam per (class, week); window of N hours; auto-grade via QuizBank answer keys + LLM grading for subjective Q; result emitted to `service-progress`. |
| 10 | Mandatory monthly exam covering completed syllabus to date | Scheduler queries student's completed Topics within month → composes exam from QuizBank scoped to those topics → `MONTHLY` exam. |
| 11 | Half-yearly and final exams | `HALF_YEARLY` (covers term 1 syllabus), `FINAL` (full year); generated similarly with broader scope. |
| 12 | Final result = avg of monthly + half-yearly + final | `AggregateResult` computed by `service-progress`: weighted average (config: monthly 30%, half-yearly 30%, final 40% — adjustable per academic policy); transcript PDF generated. |
| 13 | Extracurricular assignment + photo/video evidence | `service-extracurricular`: admin assigns activity to class/student → student uploads media (S3 signed URL) → teacher reviews & grades → counts toward holistic profile. |
| Tool | Java backend | Spring Boot 3.3 + Java 21 (records, virtual threads for I/O-heavy AI calls). |

### Additional features inferred but essential
- **Notifications**: due lessons, upcoming exams, results published, parent alerts (FCM push, email, optional SMS).
- **Accessibility**: WCAG 2.1 AA — captions on every video (auto via Whisper), screen reader, high-contrast, dyslexia font option.
- **Offline-lite (mobile)**: download today's lesson + tomorrow's quiz; sync when online (essential for spotty Indian connectivity).
- **Audit & compliance**: every minor-touching action logged; parental consent record; data export/delete (DPDP Act).
- **Anti-cheat**: full-screen lock, tab-switch detection, randomized question order, server-side timer, IP/device fingerprint logging.

---

## Phased Delivery Plan

### Phase 0 — Foundations (parallel)
0.1 Initialize `open-school-frontend` Turborepo (apps/web + apps/mobile + packages).
0.2 Initialize `open-school-backend` Gradle multi-module skeleton; common-lib; gateway-api; OpenAPI codegen.
0.3 Provision dev infra: PostgreSQL, MongoDB, Redis, MinIO (S3-compatible), Keycloak — via `docker-compose.dev.yml`.
0.4 CI: GitHub Actions — build, test, lint, container publish; pre-commit hooks; Spotless/Checkstyle/ESLint/Prettier.
0.5 Auth flow end-to-end (Keycloak ↔ backend ↔ web ↔ mobile) with one dummy `/me` endpoint.
0.6 Observability baseline (OTel, structured logs, healthchecks).
*All sub-steps parallelizable across team.*

### Phase 1 — MVP (covers requirements: base + #1 + #7-partial)
1.1 `service-academics`: ClassStandard, Subject, AcademicYear seed for Chinese curriculum (grades 1-12).
1.2 `service-academics`: Enrollment APIs + admin CMS screens (Next.js admin route group).
1.3 `service-content`: CurriculumDoc + Chapter/Topic/DailyPlan CRUD (MongoDB) + admin authoring UI.
1.4 `service-content`: ContentBlock types (VIDEO uploaded → HLS transcode worker; TEXT markdown; IMAGE; AUDIO; EXTERNAL_EMBED with domain whitelist).
1.5 Student web/mobile dashboard: "Today's lesson", calendar, progress ring.
1.6 Media pipeline: S3 signed uploads + FFmpeg transcoder worker + CDN serve.
1.7 Razorpay integration (Subscription create, webhook handler, free-tier default, plus-tier upgrade flow).
1.8 Notifications baseline (email via SES, FCM push). 
*1.1 → 1.2 → 1.3 sequential; 1.4-1.8 parallel after 1.3.*

### Phase 2 — V1 (covers #2, #4, #5, #6, #8, #9, #3-news)
2.1 `service-ai-gateway`: LLM provider abstraction (OpenAI primary, Azure OpenAI fallback); IndicTrans2 self-hosted (Python FastAPI sidecar) wrapped behind Java client; translation cache in Mongo.
2.2 Realtime translation for content blocks: pre-translate on publish + on-demand for user language; video subtitle pipeline (Whisper → translate → WebVTT per language).
2.3 `INTERACTIVE_MATH` widget (web + mobile): step solver via LLM-with-tools (SymPy MCP), hint ladder, attempt logging.
2.4 `INTERACTIVE_SIM`: JSON-schema-driven MCQ / multi-select / drag-drop / hotspot / PhET embed; admin authoring UI.
2.5 AI content generation wizard in admin CMS → `GeneratedContentDraft` review queue.
2.6 `service-assessment`: QuizBank, ExamTemplate, ExamAttempt; topic completion trigger → unlock topic test; auto-grading.
2.7 Weekly exam scheduler (Quartz/ShedLock) + window management + auto-grade.
2.8 Anti-cheat hooks (fullscreen lock, blur detection, tab-switch event logger).
2.9 `service-news`: NewsEdition CMS (rich editor + infographic uploads) + auto-translate + weekly publish job + student feed.
*2.1 blocks 2.2/2.3/2.5/2.9. 2.4 + 2.6 + 2.7 + 2.8 parallel.*

### Phase 3 — V2 (covers #3-parent, #10, #11, #12, #13)
3.1 Monthly exam scheduler — composes from syllabus completed in month.
3.2 Half-yearly and Final exam templates + scheduling per AcademicYear term boundaries.
3.3 `service-progress`: AggregateResult engine (configurable weights), transcript PDF (Apache PDFBox), parent visibility.
3.4 `service-parent`: weekly parent course modules + completion tracking + dashboard.
3.5 `service-extracurricular`: assignment + media evidence upload + teacher review workflow.
3.6 Analytics dashboard for students/parents/teachers/admins (charts via Recharts/Victory).
3.7 Mobile offline-lite caching + sync.
3.8 Accessibility audit & remediation; DPDP-Act compliance review; load test.
*3.1–3.5 parallel; 3.6 depends on 3.3; 3.7 + 3.8 cross-cutting.*

---

## Relevant Top-Level Files / Directories (to create)

**open-school-backend/**
- `settings.gradle.kts`, `build.gradle.kts` (root, Java 21, Spring Boot BOM)
- `gateway-api/` — Spring Cloud Gateway routes
- `common-lib/` — `dto/`, `exception/`, `security/`
- `service-auth/`, `service-academics/`, `service-content/`, `service-assessment/`, `service-progress/`, `service-news/`, `service-parent/`, `service-extracurricular/`, `service-ai-gateway/`, `service-payment/`, `service-notification/`
- `infra/docker-compose.dev.yml`, `infra/k8s/`
- `db/migrations/` (Flyway per service) + `mongo/seed/`
- `ai-sidecar/` — Python FastAPI for IndicTrans2 / Whisper / SymPy tools
- `media-worker/` — Java + FFmpeg transcoder
- `.github/workflows/ci.yml`

**open-school-frontend/**
- `turbo.json`, root `package.json`, `pnpm-workspace.yaml`
- `apps/web/` — Next.js 14 App Router; route groups: `(student)`, `(parent)`, `(teacher)`, `(admin)`
- `apps/mobile/` — Expo RN, file-based routing (expo-router)
- `packages/ui/`, `packages/api-client/` (OpenAPI generator), `packages/i18n/`, `packages/config/`
- `.github/workflows/ci.yml`

---

## Verification

1. **Per-service**: JUnit 5 + Spring Boot Test + Testcontainers (Postgres + Mongo + Redis) — minimum 70% coverage of service layer.
2. **API contract**: OpenAPI spec validated in CI; consumer-driven tests (Pact) between web/mobile and gateway.
3. **E2E**: Playwright suite — signup → enroll → consume daily lesson → take topic test → see result; parent flow; admin authoring flow.
4. **Mobile**: Detox/Maestro smoke flows on Android + iOS simulators.
5. **AI evals**: golden set of 100 translation pairs across 5 Indian languages (BLEU/chrF gate); math solver eval on 50 problems per grade; content-generation review SLA (admin queue p95 < 24h).
6. **Exam integrity**: simulate concurrent submissions (k6 load test, 5k concurrent), verify timer accuracy, anti-cheat events captured, no result tampering (audit log diff).
7. **Aggregate result correctness**: unit test the weighting formula across edge cases (missing exam → policy: zero vs prorate — confirm with admin).
8. **Security**: ZAP baseline scan in CI, dependency scan (Snyk/Dependabot), Keycloak token introspection test, signed S3 URL TTL test, RBAC matrix test.
9. **Performance**: web Lighthouse ≥ 90 perf/accessibility; mobile cold start < 3s; API p95 < 300ms (excluding AI).
10. **Compliance**: DPDP-Act data export/delete endpoints exercised; parental consent flow audited.

---

## Decisions (locked)
- **Frontend**: Next.js 14 (web) + React Native/Expo (mobile) in a Turborepo. Shared UI + API client.
- **Backend**: Spring Boot 3 + Java 21, modular monolith → microservices. PostgreSQL (transactional) + MongoDB (course content) + Redis + OpenSearch.
- **AI**: Cloud LLM (OpenAI primary) for generation/tutoring; open-source IndicTrans2 + NLLB self-hosted for translation; Whisper for transcription.
- **Media**: Hybrid — own S3+CDN+HLS for owned/premium; whitelisted external embeds (YouTube, Khan Academy) for the rest.
- **Payments**: Razorpay (UPI/cards/netbanking) with FREE + PLUS tiers.
- **Clients**: Web + Android + iOS from day one (mobile delivered alongside web).
- **Exam integrity**: Basic anti-cheat (fullscreen lock, tab-switch, randomized Qs).
- **Curriculum**: Chinese MOE-aligned (人教版 default), translated/localized to Indian regional languages.

## Scope Boundaries
- **In**: everything listed in requirements 1–13, plus notifications, accessibility, offline-lite mobile, audit/compliance, basic proctoring.
- **Explicitly excluded for now**: live 1:1 teacher tutoring video calls; AI webcam proctoring; advanced gamification (leaderboards beyond simple ones); marketplace for third-party content authors; certificate issuance/blockchain.

## Further Considerations (need your input before/during build)
1. **Aggregate result weighting** — propose Monthly 30% / Half-yearly 30% / Final 40%. Confirm or override.
2. **Teacher role** — do real teachers grade subjective answers & review extracurricular evidence, or is everything auto/admin-only in V1? Recommend: introduce TEACHER role in Phase 3 with grading queue.
3. **Curriculum source/licensing** — Chinese MOE textbooks are copyrighted. Plan: build our own lessons inspired by 部编版 syllabus structure (topics/competencies are facts, not copyrightable) + AI-generated content + licensed external embeds. Confirm acceptable.
4. **Languages at launch** — recommend Hindi, Bengali, Tamil, Telugu, Marathi, Gujarati, Kannada, English (8 total). Confirm shortlist.
5. **Free vs Plus boundary** — what exactly is paid? Recommend: AI tutor minutes/day, downloadable PDFs, deep analytics, parent courses premium tier. Confirm.
6. **Hosting region** — India (AWS Mumbai / Azure Pune) for DPDP-Act data residency. Confirm cloud provider.
