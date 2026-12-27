#!/usr/bin/env bash
# Decide what kind of review this run needs, and lay out what the agent reads.
#
# The agent used to make this decision, and that is how a draft skip came to count as "the
# last review" and how a 9,000-line pull request came to be waved through as "small". So
# it is made here, from the API and git, where it is the same every time.
#
# Needs: GH_TOKEN REPO PR RUN_ATTEMPT FINDINGS_FILE GITHUB_WORKSPACE GITHUB_OUTPUT,
# and optionally PROMPT_EXTRA.
# Outputs: mode (skip|light|full), reason, plugin_dir, prompt.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
cd "$GITHUB_WORKSPACE"
WORK=.claude-review
rm -rf "$WORK" "$FINDINGS_FILE"
mkdir -p "$WORK"
cp "$HERE/prompts/rules.md" "$WORK/rules.md"

out() { echo "$1=$2" >> "$GITHUB_OUTPUT"; }
skip() {
  out mode skip
  out reason "$1"
  echo "Skipping: $1"
  exit 0
}

out plugin_dir "$HERE/reviewers"

gh api "repos/$REPO/pulls/$PR" > "$WORK/pr.json"
HEAD_SHA=$(jq -r .head.sha "$WORK/pr.json")
[ "$(jq -r .state "$WORK/pr.json")" = open ] || skip "The pull request is closed."
[ "$(jq -r .draft "$WORK/pr.json")" = false ] || skip "The pull request is a draft. It gets a full review when it is marked ready."

gh api --paginate "repos/$REPO/pulls/$PR/reviews?per_page=100" | jq -s 'add // []' > "$WORK/reviews.json"
gh api --paginate "repos/$REPO/pulls/$PR/comments?per_page=100" | jq -s 'add // []' > "$WORK/comments.json"
# Only this workflow's own posts count. Anybody can put the markers in a review on a public
# repository, and a forged one would hide code from the reviewers.
jq '[.[] | select(.user.login == "github-actions[bot]")]' "$WORK/reviews.json" > "$WORK/own.json"
mv "$WORK/own.json" "$WORK/reviews.json"
jq -n --slurpfile r "$WORK/reviews.json" --slurpfile c "$WORK/comments.json" '{
  reviews: [$r[0][] | select(.body // "" | contains("<!-- claude-code-review -->")) | {submitted_at, body}],
  comments: [$c[0][] | select(.user.login == "github-actions[bot]") | {path, line, created_at, body}]
}' > "$WORK/earlier.json"

# HEAD is the merge commit actions/checkout leaves on a pull_request event, so its first
# parent is the base and `git diff HEAD^1 HEAD` is the pull request. That works at any
# size, unlike `gh pr diff`, which GitHub refuses above 300 files or 20,000 lines. The
# caller checks out at depth 1, so the parents have to be fetched.
if [ "$(git cat-file -p HEAD | grep -c '^parent ')" -ne 2 ]; then
  echo "::error title=Claude review needs the merge commit::HEAD is not a merge commit. Use actions/checkout with its default ref on a pull_request event."
  exit 1
fi
git rev-parse -q --verify 'HEAD^2' > /dev/null \
  || git fetch --quiet --no-tags --depth=2 origin "$(git rev-parse HEAD)"
git diff --numstat 'HEAD^1' HEAD > "$WORK/files.txt"
git diff --name-only --no-renames 'HEAD^1' HEAD > "$WORK/scope.txt"

# Only a review that ran every reviewer leaves this marker. Skips, documentation passes,
# failed runs and reviews from before this version do not, so none of them can hide code
# that was never fully reviewed.
LAST_FULL=$(jq -r '[.[].body // "" | capture("<!-- claude-code-review-full (?<sha>[0-9a-f]{40}) -->").sha] | last // ""' "$WORK/reviews.json")
if [ -n "$LAST_FULL" ]; then
  if [ "$LAST_FULL" = "$HEAD_SHA" ] && [ "${RUN_ATTEMPT:-1}" = 1 ]; then
    skip "This commit already had a full review."
  fi
  # A force push can leave the old commit unknown, and the API lists at most 300 files.
  # Either way the scope stays the whole pull request.
  if gh api "repos/$REPO/compare/$LAST_FULL...$HEAD_SHA" > "$WORK/compare.json" \
     && [ "$(jq -r .status "$WORK/compare.json")" = ahead ] \
     && [ "$(jq '.files | length' "$WORK/compare.json")" -lt 300 ]; then
    jq -r '.files[] | .filename, .previous_filename // empty' "$WORK/compare.json" > "$WORK/scope.txt"
  fi
fi

# Documents only. Prompts, agent definitions and CLAUDE.md are Markdown that behaves like
# code, so they get the full review.
MODE=light
while IFS= read -r f; do
  if [[ "$f" =~ (^|/)(\.claude|agents|commands|skills|prompts)/ ]] \
     || [[ "$f" =~ (^|/)(CLAUDE|AGENTS)\.md$ ]] \
     || ! [[ "$f" =~ \.(md|rst|adoc|png|jpe?g|gif|webp)$ ]]; then
    MODE=full
    break
  fi
done < "$WORK/scope.txt"
out mode "$MODE"
echo "Mode: $MODE. Last full review: ${LAST_FULL:-none}. Files in scope: $(wc -l < "$WORK/scope.txt")."

PROMPT="$(cat "$HERE/prompts/$MODE.md" "$HERE/prompts/output.md")"
if [ -n "${PROMPT_EXTRA:-}" ]; then
  PROMPT+=$'\n\n## For this repository\n\n'"$PROMPT_EXTRA"$'\n'
fi
# Last, because an agent that ends its turn early is the one failure nothing can recover.
PROMPT+=$'\n'"$(cat "$HERE/prompts/last.md")"
PROMPT=${PROMPT//@@REPO@@/"$REPO"}
PROMPT=${PROMPT//@@PR@@/"$PR"}
PROMPT=${PROMPT//@@FINDINGS_FILE@@/"$FINDINGS_FILE"}
DELIM="PROMPT_$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')"
{
  echo "prompt<<$DELIM"
  echo "$PROMPT"
  echo "$DELIM"
} >> "$GITHUB_OUTPUT"
