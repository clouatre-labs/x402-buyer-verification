#!/usr/bin/env bash
# bootstrap.sh - Idempotent repo setup for repos created from clouatre-labs/template-exp-repo.
# Run from within the cloned repo: bash scripts/bootstrap.sh [--apply]
# Requires: gh CLI authenticated with repo write access (admin for --apply).
#
# --apply creates the repo branch ruleset directly instead of printing the
# command. Without it, the script prints the ruleset JSON for manual review.
#
# Labels are managed org-wide by clouatre-labs/.github (apply-org-settings.sh).

set -euo pipefail

REPO=$(gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null || echo "")
if [ -z "$REPO" ]; then
  echo "ERROR: could not detect repo. Run this script from within the cloned repository."
  exit 1
fi

echo "Next step: the repo branch ruleset."
echo "Two layers apply: the org ruleset 'Main Branch Protection' already covers"
echo "this repo org-wide (clouatre-labs/.github); the repo ruleset below adds the"
echo "repo-specific required checks. It is the authoritative layer for adopters"
echo "outside the org."
echo ""

RULESET_BODY=$(cat <<EOF
{
  "name": "main-protection",
  "target": "branch",
  "enforcement": "active",
  "conditions": {
    "ref_name": {
      "include": ["refs/heads/main"],
      "exclude": []
    }
  },
  "bypass_actors": [
    {
      "actor_id": 5,
      "actor_type": "RepositoryRole",
      "bypass_mode": "pull_request"
    }
  ],
  "rules": [
    {"type": "deletion"},
    {"type": "non_fast_forward"},
    {"type": "required_signatures"},
    {
      "type": "commit_message_pattern",
      "parameters": {
        "name": "DCO Sign-off",
        "operator": "contains",
        "pattern": "Signed-off-by:",
        "negate": false
      }
    },
    {
      "type": "pull_request",
      "parameters": {
        "required_approving_review_count": 0,
        "require_code_owner_review": true,
        "dismiss_stale_reviews_on_push": false,
        "require_last_push_approval": false,
        "allowed_merge_methods": ["squash"]
      }
    },
    {
      "type": "required_status_checks",
      "parameters": {
        "strict_required_status_checks_policy": true,
        "required_status_checks": [
          {"context": "CI Result", "integration_id": null},
          {"context": "Security Result", "integration_id": null},
          {"context": "Lint markdown", "integration_id": null}
        ]
      }
    }
  ]
}
EOF
)

if [ "${1:-}" = "--apply" ]; then
  echo "Creating ruleset via API (requires repo admin access)..."
  gh api "repos/$REPO/rulesets" -X POST --input - <<<"$RULESET_BODY" --jq '.name + " (" + (.id | tostring) + ")"'
  echo "Ruleset created."
else
  echo "Run the following command (requires repo admin access), or re-run with --apply:"
  echo ""
  echo "gh api repos/$REPO/rulesets -X POST --input - <<'RULESET'"
  echo "$RULESET_BODY"
  echo "RULESET"
fi