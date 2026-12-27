# `claude-pr-review`

Reviews a pull request with Claude Code and posts the findings as **one** GitHub review,
with the run's duration, turn count and cost in the body. Fails the check when a
required reviewer did not run.

```yaml
      - name: Checkout repository
        uses: actions/checkout@v7
        with:
          fetch-depth: 1

      - uses: jantman/github-actions-workflows/claude-pr-review@v1
        with:
          claude_code_oauth_token: ${{ secrets.CLAUDE_CODE_OAUTH_TOKEN }}
```

Full caller workflow: [`examples/claude-pr-review.yml`](../examples/claude-pr-review.yml).
It is the same in every repository — copy it verbatim.

## How a review works

[`prepare.sh`](prepare.sh) decides what the run needs before any agent starts:

| mode | when | what happens |
|---|---|---|
| `skip` | The pull request is a draft or closed, or nothing changed since the last full review (re-run the job to force another) | Posts one line. No agent runs, so it costs nothing. |
| `light` | Only documents changed since the last full review | One pass that checks the documents against the code |
| `full` | Everything else | The whole pull request, every time, not just the new commits |

A full review runs four reviewers in parallel, each on its own area: data and logic,
security, interfaces and operations, tests and requirements. They may write and run small
scripts to check a suspicion. Validators then try to disprove what they found. A finding
is dropped only when it is disproved, purely a matter of style, or names no trigger. One
that nobody could settle is posted as **Unconfirmed**.
Findings already on the pull request are not repeated.

High and medium findings become inline comments. Low ones are folded into the review body.

The agents are in [`reviewers/agents/`](reviewers/agents/) and the prompts in
[`prompts/`](prompts/). [`prompts/rules.md`](prompts/rules.md) says what counts as a
finding, and applies to every reviewer.

Expect several dollars and 5 to 20 minutes for a large pull request, and some false
alarms. This is tuned for repositories where nobody else reviews the code.

## A green check is not evidence that a review happened

That has been false twice, for months each time. First `Skill` was missing from the
allowlist, so the review plugin was silently denied. Later a new default model judged
every change too small for the plugin's reviewers, and posted "No issues found" after
reading a fraction of the diff. Hence:

- **The check counts the reviewers in the transcript** and fails unless all four ran. The
  agent's own account is not used. A reviewer that never ran `git diff`, was cut
  off or came back empty does not count. The same count is in the review's footer.
- **The model is pinned** to an exact version, and the prompts and reviewers live here
  instead of in a plugin that changes on its own. Update them deliberately.
- **Changed files that nobody read are listed** in the review, and withhold the marker below.
- **Only a complete full review leaves a `<!-- claude-code-review-full <sha> <base> -->` marker.**
  Skips, light passes and failed runs never count as having reviewed the code. Markers
  count only from `github-actions[bot]`, so keep the default `github_token`.
- **No enumerated `Bash(cmd:*)` allowlist.** Every unlisted command is a *silent denial*.
- `display_report` and `show_full_output` are on, and the transcript and session logs are
  uploaded as `claude-pr-review-logs-*`. Reach for that artifact first when a review looks
  wrong.
- An `is_error` result fails the check. Denied tool calls are a warning, and are counted in
  the footer.

> [!IMPORTANT]
> **Agent mode does not merge a base tool set into `--allowedTools`.** The list in
> `allowed_tools` is the entire allowlist; anything absent from it is absent from the
> run. (Tag mode *does* merge, which is why [`claude-mention`](../claude-mention/)'s
> default is much shorter. Do not copy one default to the other.)

## The agent does not post to GitHub. This action does.

The agent writes its findings to a JSON file and this action turns them into a single
`POST /pulls/N/reviews`, so they arrive together with a summary and the cost.

Reviews are authored by `github-actions[bot]`, not `claude[bot]`: claude-code-action
revokes its own GitHub App token in an `if: always()` step before the posting step runs.
Hence the attribution line in every review body, and the hidden
`<!-- claude-code-review -->` marker that later runs use to find their own previous
reviews. **The markers are a contract — keep them byte-identical across repositories and
versions.**

The runner needs `perl` with `MIME::Base64` for the redaction, which `ubuntu-latest` has.

### Failure paths

Each of these has happened at least once:

| situation | what the action does |
|---|---|
| Fewer than four reviewers ran | Posts what there is with a warning, then **fails** |
| Findings file missing, unparseable, or the wrong shape | Posts the agent's raw final message from the transcript, then **fails** |
| GitHub 422s the batched review (a finding on a line the diff doesn't touch) | Retries once with the findings folded into the body |
| Any non-422 rejection | Does **not** retry — it may have created the review server-side, and a retry would double-post |
| Review body too long for GitHub | Leaves out the last findings and the full-review marker, with a pointer to the log artifact |
| A finding with no usable `path` or `line` | Goes in the review body rather than taking the whole batch down with it |
| A finding with no usable `body` | Posts the finding as raw JSON and leaves out the full-review marker |

## What the caller is responsible for

Run no other Claude step after this one in the same job. The variables that pin the
reviewers' model and keep them in the foreground stay set until the job ends.

Two of these cannot move into a composite action: by the time one runs, the runner is up
and the token is minted.

1. **The fork guard.**
   `if: github.event.pull_request.head.repo.full_name == github.repository`
   A fork pull request gets no secrets, so `CLAUDE_CODE_OAUTH_TOKEN` is empty and the
   action fails red on somebody else's contribution. Always true on a repository that
   takes no fork PRs.
   > Do **not** switch to `pull_request_target` to "fix" fork PRs — that runs with
   > secrets against untrusted code.
2. **`permissions`.** Notably `id-token: write` for the OIDC exchange, and
   `actions: read` — without it the CI MCP server is skipped with only a warning in the
   log, and the reviewer silently loses the ability to read CI results.
3. **`concurrency`**, so a new push supersedes the review it interrupted rather than
   burning a full agent run on code that no longer exists.
4. **`actions/checkout`** with its default ref, at any depth — see
   [Conventions](../README.md#conventions). The review reads the pull request's diff from
   the merge commit that this leaves at `HEAD`.

## Testing a change

**A change to the *caller workflow* cannot be tested by the pull request that makes it.**
claude-code-action refuses to run when the workflow file differs from the copy on the
default branch — that guard is what stops a pull request from rewriting the workflow to
steal the OAuth token — and it exits 0 when it skips. Merge first; the next pull request
gets a real review. Look for `Exiting due to workflow validation skip`.

A validation skip finishes in ~10s and uploads no logs. A real run takes a minute or
more and uploads `execution-output.json`.

**A change to *this action* does not have that problem**, which is most of the reason
this repository exists: the workflow file is unchanged, so validation passes, and in
this repository `./claude-pr-review` resolves to the pull request's checked-out copy.

The flip side is the same hole the validation guard exists to close: in *this*
repository a pull request can change what the workflow does without changing the
workflow file. Fork PRs get no secrets and are skipped, so it is bounded to people with
push access — the same trust boundary as the mention job. The same people could already
run anything in CI, which is why the reviewers may run the pull request's code. That does
not cover the authors of its dependencies, and the reviewers' shell holds repository
tokens, so they are told not to install a package that the pull request adds or changes,
and to install nothing when it changes where packages come from or what runs on install.
That is an instruction, not a sandbox, and the full-review marker does not withstand code
that sets out to forge it. Tokens are redacted from the logs and the review. Consumers pinned at `@v1` are
unaffected, since a pull request in their repository cannot reach this action.

**Before moving `v1` for a change to the prompts, the reviewers or the model**, open a
pull request that plants bugs which only show on particular inputs, and check that the
review reports them. A review that finds nothing looks the same as a review of clean code.
Make it large, or replay a big pull request whose bugs are known: even a review that skims
finds most of the bugs in a 250-line change.

## Inputs

| input | required | default | |
|---|---|---|---|
| `claude_code_oauth_token` | yes | — | Generate with `claude setup-token`. |
| `github_token` | no | `${{ github.token }}` | Posts the review; needs `pull-requests: write`. |
| `model` | no | see [`action.yml`](action.yml) | Used by the coordinator and every reviewer. Pinned to an exact version. |
| `allowed_tools` | no | see [`action.yml`](action.yml) | The **complete** `--allowedTools` list. Override only to add — removing `Task`, `Write` or `Bash` breaks the review. |
| `prompt_extra` | no | `''` | Extra review instructions. Inserted after the findings-file contract, but **before** the non-interactive block, which must stay last. |
| `retention_days` | no | `14` | Log artifact retention. World-readable on a public repository. |
| `claude_avatar` | no | github.com/claude's avatar | Used in the review heading and job summary. |

## Outputs

| output | |
|---|---|
| `mode` | `full`, `light` or `skip`. |
| `reviewers` | How many of the four required reviewers ran. |
| `ran` | `"true"` when the agent actually started (produced an execution file). |
| `cost` | Total USD to 4dp. Empty when the agent did not run. |
| `denials` | `permission_denials_count` from the result block. |
| `review_url` | `html_url` of the review that was posted, when one was. |
