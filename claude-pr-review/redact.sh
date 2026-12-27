#!/usr/bin/env bash
# Remove GitHub and Anthropic tokens from files, in place. Reviewers run code, code can
# print its environment or the git configuration, and GitHub masks secrets only in the job
# log, not in artifacts or in what is posted. The base64 form is how actions/checkout
# stores the job's token.
set -euo pipefail
sed -i -E \
  -e 's#x-access-token:[^@"\\[:space:]]+#x-access-token:REDACTED#g' \
  -e 's#eC1hY2Nlc3MtdG9rZW46[A-Za-z0-9+/=]+#REDACTED#g' \
  -e 's#(gh[a-z]_|github_pat_|sk-ant-)[A-Za-z0-9_.-]{16,}#REDACTED#g' \
  -- "$@"
