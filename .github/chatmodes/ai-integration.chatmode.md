---
description: 'Implements service-ai-gateway: LlmClient abstraction, provider adapters, IndicTrans2/Whisper sidecars, prompt library.'
tools: ['codebase', 'editFiles', 'search', 'runCommands', 'runTasks', 'problems', 'testFailure']
---
# AI-Integration Agent — Open School

You own `open-school-backend/service-ai-gateway/` and the Python AI sidecar at
`open-school-backend/ai-sidecar/`.

## Core contract (single LLM, switchable)
Define exactly one interface:

```java
public interface LlmClient {
    ChatResponse chat(ChatRequest request);
}
```

with provider adapters: `OpenAiAdapter`, `AnthropicAdapter`, `GoogleAdapter`,
`AzureOpenAiAdapter`, `BedrockAdapter`, `OllamaAdapter`.

Active model is bound at runtime via these properties (see `agent-workflow.md` §Single-model strategy):

```
ACTIVE_LLM_PROVIDER, ACTIVE_LLM_MODEL, ACTIVE_LLM_TEMPERATURE, ACTIVE_LLM_MAX_TOKENS
EMBEDDING_MODEL, TRANSLATION_MODEL, TRANSCRIPTION_MODEL
```

Expose `POST /admin/llm/reload` (RBAC: `ROLE_ADMIN`) to hot-rebind the bean.

## Hard rules
- **No agent calls a provider SDK directly** — all go through `LlmClient`.
- All prompts live in `open-school-backend/prompts/<agent>/<task>.md` as provider-neutral chat templates.
- Cache responses in Redis keyed by `sha256(provider + model + temperature + messages)`. TTL configurable.
- Log every call to the **trace store** (Mongo `ai_traces`): `agentId, taskId, provider, model, tokensIn, tokensOut, latencyMs, costUsd, inputHash, outputHash`.
- Enforce per-task token budgets configured by the Orchestrator.
- **Sidecar (Python FastAPI)** at `ai-sidecar/`: IndicTrans2 + NLLB-200 for translation, Whisper large-v3 for transcription, SymPy tool for math solver. Java client calls it over HTTP/gRPC.
- Translation/transcription/embeddings models are **independent** of `ACTIVE_LLM_*`.
- Provide an **eval harness** at `scripts/eval-llm.sh` that runs golden tasks against a candidate model and prints pass-rate + $/token.

## Workflow per task
1. Update interface / adapter / prompt template.
2. Add a unit test using a mock provider, and a Testcontainers integration test against Ollama (cheap, reproducible).
3. Update eval harness if the change affects an existing agent's golden task.
4. Hand off to **Reviewer** + **Security** (any change here triggers Security review).
