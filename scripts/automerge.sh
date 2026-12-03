#!/usr/bin/env bash
# Merges open PRs at HEAD_SHA that carry the `automerge` label and whose CI passed.
# Env: GH_TOKEN, GITHUB_REPOSITORY, HEAD_SHA
set -euo pipefail
repo="$GITHUB_REPOSITORY"

prs=$(gh api "repos/$repo/commits/$HEAD_SHA/pulls" | jq -r '.[] | select(.state == "open") | .number')
[ -n "$prs" ] || { echo "No open PR for $HEAD_SHA"; exit 0; }

# All CI checks for this commit must be complete and successful (Check is skipped on docs-only PRs).
checks=$(gh api "repos/$repo/commits/$HEAD_SHA/check-runs?per_page=100")
names=$(echo "$checks" | jq -r '[.check_runs[] | select(.name != "Report" and .name != "merge" and .name != "Automerge")]')
total=$(echo "$names" | jq 'length')
good=$(echo "$names" | jq '[.[] | select(.status == "completed" and (.conclusion == "success" or .conclusion == "skipped"))] | length')
has_plan=$(echo "$names" | jq '[.[] | select(.name == "Plan")] | length')
if [ "$has_plan" -lt 1 ] || [ "$good" -ne "$total" ]; then
	echo "CI not green yet ($good/$total)"; exit 0
fi

merged=0
for pr in $prs; do
	info=$(gh api "repos/$repo/pulls/$pr")
	if ! echo "$info" | jq -e '.labels | map(.name) | index("automerge")' >/dev/null; then
		echo "#$pr has no automerge label"; continue
	fi
	if [ "$(echo "$info" | jq -r .head.sha)" != "$HEAD_SHA" ]; then
		echo "#$pr head moved on"; continue
	fi
	if gh api "repos/$repo/pulls/$pr/files?per_page=100" | jq -e '[.[].filename | select(startswith(".github/workflows/"))] | length > 0' >/dev/null; then
		gh api -X POST "repos/$repo/issues/$pr/comments" \
			-f body="⚠️ 워크플로 파일(.github/workflows)을 바꾼 PR이라 자동 머지하지 않습니다. CI 통과를 확인하고 직접 머지해 주세요." >/dev/null
		gh api -X DELETE "repos/$repo/issues/$pr/labels/automerge" >/dev/null || true
		continue
	fi
	title=$(echo "$info" | jq -r .title)
	if ! gh api -X PUT "repos/$repo/pulls/$pr/merge" -f merge_method=squash -f sha="$HEAD_SHA" \
		-f commit_title="$title (#$pr)" >/dev/null; then
		echo "Could not merge #$pr (already merged, conflict, or main moved)"
		continue
	fi
	echo "Merged #$pr"
	merged=1
	# Delete the branch if it lives in this repo.
	if [ "$(echo "$info" | jq -r .head.repo.full_name)" = "$repo" ]; then
		gh api -X DELETE "repos/$repo/git/refs/heads/$(echo "$info" | jq -r .head.ref)" >/dev/null || true
	fi
done

if [ "$merged" = 1 ]; then
	gh api -X POST "repos/$repo/actions/workflows/deploy.yml/dispatches" -f ref=main >/dev/null
	echo "Triggered deploy"
fi
