#!/usr/bin/env bash
# Writes a short CI result comment on the PR (one comment, updated in place).
# Env: GH_TOKEN, GITHUB_REPOSITORY, HEAD_SHA, RUN_ID
set -euo pipefail

PR=$(gh api "repos/$GITHUB_REPOSITORY/commits/$HEAD_SHA/pulls" | jq -r '[.[] | select(.state == "open")][0].number // empty')
if [ -z "$PR" ]; then
	echo "No open PR for $HEAD_SHA yet; skipping comment."
	exit 0
fi

marker="<!-- ci-summary -->"
jobs=$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$RUN_ID/jobs?per_page=100")
failed=$(echo "$jobs" | jq -c '.jobs[] | select(.conclusion == "failure" or .conclusion == "cancelled") | select(.name != "Report")')

if [ -z "$failed" ]; then
	body="$marker
✅ CI 통과 (Lint, Format, Test, Build)"
else
	body="$marker
❌ CI 실패"
	while IFS= read -r job; do
		id=$(echo "$job" | jq -r .id)
		name=$(echo "$job" | jq -r .name)
		step=$(echo "$job" | jq -r '[.steps[] | select(.conclusion == "failure")][0].name // "?"')
		tail=$(gh api "repos/$GITHUB_REPOSITORY/actions/jobs/$id/logs" 2>/dev/null \
			| sed -E 's/^[0-9T:.\-]+Z //' \
			| grep -vE '^##\[(group|endgroup)\]|^\s*$' \
			| grep -B2 -A2 -iE 'error|fail|✗|diff in|warning\[|expected' \
			| grep -vE 'Process completed with exit code' \
			| tail -n 25 || true)
		body="$body

**$name** — 실패한 단계: \`$step\`
\`\`\`
${tail:-(로그 요약 없음)}
\`\`\`"
	done <<< "$failed"
	body="$body

로컬 재현: \`selene .\` · \`stylua --check .\` (고치기: \`stylua .\`) · \`lune run scripts/test\` · \`scripts/build.sh\`"
fi

existing=$(gh api "repos/$GITHUB_REPOSITORY/issues/$PR/comments?per_page=100" \
	| jq -r --arg m "$marker" '[.[] | select(.user.login == "github-actions[bot]" and (.body | startswith($m)))][0].id // empty')

if [ -n "$existing" ]; then
	gh api -X PATCH "repos/$GITHUB_REPOSITORY/issues/comments/$existing" -f body="$body" >/dev/null
elif [ -n "$failed" ]; then
	gh api -X POST "repos/$GITHUB_REPOSITORY/issues/$PR/comments" -f body="$body" >/dev/null
fi
echo "$body"
