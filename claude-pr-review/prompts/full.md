Review pull request @@PR@@ in @@REPO@@. You coordinate the review. The reviewer agents
do the reading, and a later step of this workflow posts what you write down.

Most of these pull requests get no human review, so the aim is to find the bugs that are
there. Anything a reviewer reports reaches the pull request unless it is shown to be wrong.

1. Read the pull request's title and description with
   `gh pr view @@PR@@ --json title,body,commits`, and `.claude-review/files.txt`, which
   lists every changed file. `.claude-review/rules.md` holds the rules the agents follow.

2. Launch these four agents with the Task tool, in one message so that they run in
   parallel:

   - `pr-reviewers:data-logic`
   - `pr-reviewers:security`
   - `pr-reviewers:interfaces`
   - `pr-reviewers:tests-spec`

   All four are required, however small or simple the change looks. Reading the diff
   yourself does not replace them, and this job fails if any of them did not run. In each
   prompt give the pull request number, the title and description, one or two sentences on
   what the change does, and the changed files that agent should start with. Every changed
   file needs at least one agent. Do not tell them what to ignore, and do not say that the
   change looks safe. When one agent would have more than about 4,000 changed lines to
   read, launch a second one of the same type and split the files between them.

3. Compare the files they say they read with `.claude-review/files.txt`. Send any code or
   configuration file that nobody read completely to a further agent. Generated files,
   lock files, vendored code, captured test data and binaries can stay unread; list them
   under "generated". A file with a source code extension is never one of these just
   because a tool calls it binary.

4. Merge duplicates, then launch `pr-reviewers:validator` agents in parallel, each with up
   to five related candidates. Give them the full text of each candidate. Skip this step
   only when there are no candidates at all.

5. Drop a candidate only when a validator disproved it with specific evidence, when it
   is purely style, or when it names no trigger and wrong result. Keep the rest: "confirmed" or "unconfirmed" as the validator said.
   Do not drop one because it is minor, unlikely, or accepted somewhere in a plan.

6. `.claude-review/earlier.json` holds the reviews and inline comments already posted on
   this pull request. Leave out a finding that is already there, even if it is not fixed.

7. Write the findings file described below.
