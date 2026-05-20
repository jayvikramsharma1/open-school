# Open School — Chat Modes (Option A: in-VS-Code multi-agent)

This directory contains one **VS Code chat mode** per agent role defined in
[`agent-workflow.md`](../../agent-workflow.md). Together they implement the
single-LLM-but-switchable multi-agent workflow described in
[`plan.md`](../../plan.md).

## How to use

1. Open the Copilot Chat panel in VS Code.
2. Click the **chat mode dropdown** at the top of the chat (default is "Ask").
3. Pick the role you want to act as (e.g. `Backend-Java Builder`).
4. The system prompt for that role becomes active for the next messages.
5. **Pick your single active model** from the model picker (top-right of chat).
   Every chat mode shares whatever model you select — that is the
   `ACTIVE_LLM_MODEL` knob from `agent-workflow.md`. Switch any time.

## Daily loop

| Step | Chat mode | What you do |
|------|-----------|-------------|
| 1 | `Orchestrator` | "Give me the next task from plan.md" |
| 2 | matching specialist (e.g. `Backend-Java Builder`) | Hand the task; agent edits files |
| 3 | `Reviewer` | Review the diff |
| 4 | `QA / Test` | Add/run tests |
| 5 | `Security / Compliance` | (Required for auth, payments, minor-data PRs) |
| 6 | back to `Orchestrator` | Mark task done, move to next |

## Files

- `orchestrator.chatmode.md` — top-level coordinator, reads `plan.md`
- `architect.chatmode.md` — ADRs, module boundaries, sequence diagrams
- `spec-writer.chatmode.md` — OpenAPI, JSON Schema, DDL
- `backend-builder.chatmode.md` — Spring Boot service implementation
- `frontend-web.chatmode.md` — Next.js web app
- `mobile-rn.chatmode.md` — React Native / Expo app
- `db-schema.chatmode.md` — Flyway + MongoDB schemas
- `ai-integration.chatmode.md` — `service-ai-gateway`, IndicTrans2, Whisper
- `media-pipeline.chatmode.md` — S3 + FFmpeg HLS + CDN
- `devops.chatmode.md` — Docker, K8s, GitHub Actions
- `content-author.chatmode.md` — Curriculum lessons, news, quizzes
- `reviewer.chatmode.md` — Code review
- `qa-test.chatmode.md` — Test authoring & execution
- `security.chatmode.md` — Threat model, ZAP, DPDP audit (blocking veto)
- `docs.chatmode.md` — READMEs, ADR index, API docs
- `eval.chatmode.md` — BLEU/chrF, math-solver eval, LLM-judge
