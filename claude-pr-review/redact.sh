#!/usr/bin/env bash
# Remove GitHub and Anthropic tokens from files, in place. Reviewers run code, code can
# print its environment or the git configuration, and GitHub masks secrets only in the job
# log, not in artifacts or in what is posted. The base64 form is how actions/checkout
# stores the job's token. The patterns match only the shapes of real tokens, because they
# also run over code: `weight_sensor_controller` and `x-access-token:${TOKEN}` must survive.
set -euo pipefail
sed -i -E \
  -e 's#x-access-token:[A-Za-z0-9_][^@"\\[:space:]]+#x-access-token:REDACTED#g' \
  -e 's#eC1hY2Nlc3MtdG9rZW46[A-Za-z0-9+/=]+#REDACTED#g' \
  -e 's#(gh[opsur]_([0-9]+_)?[A-Za-z0-9]{30}|github_pat_[A-Za-z0-9]{16}|sk-ant-[a-z]+[0-9]+-)[A-Za-z0-9_.-]*#REDACTED#g' \
  -- "$@"
