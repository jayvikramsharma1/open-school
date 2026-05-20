# GitHub Copilot Coding Agent — Setup Runbook

Follow these steps once to wire up the autonomous coding agent for Open School.

---

## Prerequisites

| Tool | Install |
|------|---------|
| `gh` CLI | `brew install gh` then `gh auth login` |
| `yq` | `brew install yq` |
| `jq` | `brew install jq` |
| Git | pre-installed on macOS |

---

## Step 1 — Create GitHub repos

The project uses **two repos** (or a monorepo — your choice):

| Repo | Purpose |
|------|---------|
| `<org>/open-school-backend` | Spring Boot multi-module |
| `<org>/open-school-frontend` | Turborepo (Next.js + Expo) |

```bash
export ORG=your-github-org   # e.g. your GitHub username or org name
gh repo create "$ORG/open-school-backend" --private --enable-issues --enable-projects
gh repo create "$ORG/open-school-frontend" --private --enable-issues --enable-projects
```

---

## Step 2 — Push the workspace scaffold

```bash
cd /path/to/open-school-1
git init
git remote add origin https://github.com/$ORG/open-school-backend.git
git add .
git commit -m "chore: initial scaffold + Copilot coding agent setup"
git push -u origin main
```

---

## Step 3 — Apply labels

```bash
chmod +x scripts/setup-github.sh
ORG=your-org ./scripts/setup-github.sh
```

Or manually one-by-one:
```bash
gh label create "agent:backend-builder" --repo "$ORG/open-school-backend" \
  --color "0075ca" --description "Backend-Java Builder" --force
# ... (repeat for each entry in .github/labels.yml)
```

---

## Step 4 — Enable Copilot Coding Agent in GitHub Settings

1. Go to **`https://github.com/<org>/open-school-backend/settings/copilot`**
2. Under **"Coding agent"** → click **Enable**
3. Check **"Allow Copilot to create pull requests"**
4. Repeat for `open-school-frontend`

> **Note**: As of 2025, Copilot coding agent is available on GitHub Copilot Enterprise and some Copilot Business plans. If you don't see the setting, verify your plan at `github.com/settings/billing`.

---

## Step 5 — Set up Branch Protection

```bash
# Require PR + review before merging main
gh api repos/$ORG/open-school-backend/branches/main/protection \
  --method PUT \
  --field required_status_checks='{"strict":true,"contexts":["backend-ci"]}' \
  --field enforce_admins=false \
  --field required_pull_request_reviews='{"required_approving_review_count":1}' \
  --field restrictions=null
```

---

## Step 6 — Create your first agent issue

1. Go to `https://github.com/<org>/open-school-backend/issues/new/choose`
2. Pick the template matching the work you want done, e.g. **"Backend-Java Builder Task"**
3. Fill in the form (plan.md reference, target module, scope)
4. Submit the issue
5. **Assign it to `@copilot`** in the right-hand sidebar

Copilot will:
1. Read `.github/copilot-instructions.md` to understand its role
2. Read `plan.md` and `agent-workflow.md`
3. Implement the task in a branch
4. Open a PR with the standard description template
5. Add the `review:needed` label

---

## Step 7 — Workflow for ongoing development

```
Human / Orchestrator chat mode
  └─ Creates issue with agent:* label
        └─ Assigns to @copilot
              └─ Agent implements on branch
                    └─ PR opened with review:needed
                          └─ Human reviews + merges (or Reviewer agent reviews first)
```

**To kick off Phase 0** (foundations), create issues in this order:

| # | Template | Task |
|---|----------|------|
| 1 | architect | ADR-0001: Modular monolith decision |
| 2 | devops | docker-compose.dev.yml with Postgres, MongoDB, Redis, Keycloak |
| 3 | spec-writer | OpenAPI skeleton for service-auth + service-academics |
| 4 | db-schema | Baseline Flyway migrations for service-auth |
| 5 | backend-builder | service-auth — Keycloak realm import + resource server config |

---

## Troubleshooting

| Issue | Fix |
|-------|-----|
| Agent ignores scope boundaries | Verify `agent:*` label is on the issue; check `copilot-instructions.md` was pushed |
| Agent cannot find plan.md | Ensure `plan.md` and `agent-workflow.md` exist at repo root |
| PR not opened | Check "Allow Copilot to create pull requests" is enabled in settings |
| Coverage gate fails | Agent will retry up to 3×; after that it adds `needs-human` |
| Label doesn't exist | Re-run `setup-github.sh` or create label manually with `gh label create` |
