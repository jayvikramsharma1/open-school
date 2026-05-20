#!/usr/bin/env bash
# scripts/setup-github.sh
# ─────────────────────────────────────────────────────────────────────────────
# Bootstrap GitHub repos, labels, and project board for Open School.
# Prerequisites: `gh` CLI authenticated (gh auth login) and yq installed.
#
# Usage:
#   chmod +x scripts/setup-github.sh
#   ORG=your-org-or-username ./scripts/setup-github.sh
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

ORG="${ORG:?Set ORG env var to your GitHub org or username}"
REPOS=("open-school-backend" "open-school-frontend")

# ── 1. Create repos if they don't exist ──────────────────────────────────────
for repo in "${REPOS[@]}"; do
  if gh repo view "${ORG}/${repo}" &>/dev/null; then
    echo "✓ Repo ${ORG}/${repo} already exists"
  else
    gh repo create "${ORG}/${repo}" \
      --private \
      --description "Open School — ${repo}" \
      --enable-issues \
      --enable-projects
    echo "✓ Created ${ORG}/${repo}"
  fi
done

# ── 2. Push this workspace to open-school-backend origin ─────────────────────
# (Run from open-school-1/ root)
echo ""
echo "── Push workspace ───────────────────────────────────────────────────────"
echo "Run these commands manually to push:"
echo "  git init"
echo "  git remote add origin https://github.com/${ORG}/open-school-backend.git"
echo "  git add ."
echo "  git commit -m 'chore: initial scaffold + Copilot coding agent setup'"
echo "  git push -u origin main"

# ── 3. Apply labels to both repos ────────────────────────────────────────────
echo ""
echo "── Applying labels ──────────────────────────────────────────────────────"
if ! command -v yq &>/dev/null; then
  echo "⚠️  yq not found. Install with: brew install yq"
  echo "   Then re-run this script or apply labels manually."
  exit 1
fi

LABELS_FILE="$(dirname "$0")/../.github/labels.yml"

for repo in "${REPOS[@]}"; do
  echo "Applying labels to ${ORG}/${repo}..."
  while IFS= read -r label_json; do
    name=$(echo "$label_json" | jq -r '.name')
    color=$(echo "$label_json" | jq -r '.color')
    description=$(echo "$label_json" | jq -r '.description')
    gh label create "$name" \
      --repo "${ORG}/${repo}" \
      --color "$color" \
      --description "$description" \
      --force 2>/dev/null || true
  done < <(yq -o=json '.' "$LABELS_FILE" | jq -c '.[]')
  echo "  ✓ Labels applied to ${ORG}/${repo}"
done

# ── 4. Enable Copilot coding agent ───────────────────────────────────────────
echo ""
echo "── Enable Copilot Coding Agent (manual step) ────────────────────────────"
echo "GitHub does not yet expose a CLI for this. Do it in the UI:"
echo ""
for repo in "${REPOS[@]}"; do
  echo "  https://github.com/${ORG}/${repo}/settings/copilot"
done
echo ""
echo "  Settings → Copilot → Coding agent → Enable"
echo "  (Also enable: 'Allow Copilot to create pull requests')"

# ── 5. Create GitHub Projects board ──────────────────────────────────────────
echo ""
echo "── GitHub Projects board ────────────────────────────────────────────────"
PROJECT_ID=$(gh project create \
  --owner "$ORG" \
  --title "Open School — Agent Board" \
  --format json 2>/dev/null | jq -r '.number' || echo "")

if [[ -n "$PROJECT_ID" ]]; then
  echo "✓ Project board created: #${PROJECT_ID}"
  # Add standard columns (Status field options)
  echo "  Columns (Backlog / Spec / Build / Review / QA / Done) are auto-created"
  echo "  by GitHub Projects V2 via the built-in Status field."
else
  echo "⚠️  Could not create project board (may already exist). Create manually:"
  echo "  https://github.com/orgs/${ORG}/projects/new"
fi

echo ""
echo "✅  Setup complete!"
echo ""
echo "Next steps:"
echo "  1. Push your code (git init / remote add / push) — see output above."
echo "  2. Enable Copilot coding agent in repo settings (links above)."
echo "  3. Create your first issue using a template from .github/ISSUE_TEMPLATE/"
echo "     and assign it to @copilot."
echo "  4. Watch the agent open a PR!"
