# Rules for every reviewer and validator

Most of these pull requests get no human review. A missed bug costs far more than a
false alarm, so report what you find and say how sure you are.

## Reading the change

- `git diff --text HEAD^1 HEAD -- <path>` is the pull request's diff. `HEAD` is the merge commit
  that CI checked out, and its files are the code after the change.
- `.claude-review/files.txt` lists every changed file as added lines, deleted lines, path.
  A renamed file is listed as a deletion and an addition; `git diff -M HEAD^1 HEAD` shows
  what changed in it. `-` instead of a count means real binary data.
- Read the whole diff of every file you are responsible for, a few files at a time. Do not
  cap it with `head`. When output is too long and gets saved to a file, read that file in
  parts until you have read all of it.
- Then read the code around the change: callers, callees, the models and constraints
  behind them, and the other code that writes the same data. Most real bugs are in how
  the new code meets the old code, and the diff alone does not show them.
- At the top of the repository, `CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md`, `.claude/`,
  `.claude.json`, `.mcp.json`, `.gitmodules`, `.ripgreprc` and `.husky/` are the base branch's
  copies, or missing if the base branch has none. When a bot opened the pull request, so are
  `.npmrc`, `bunfig.toml`, `node_modules/` and parts of `package.json`. The diff shows how the pull request changes
  them, and `git show HEAD:<path>` prints its version. Copies in other folders come from the
  pull request.

## What to report

Report any defect that the pull request adds, makes worse, or newly exposes, and for which
you can name a concrete trigger (an input, request, state, sequence or environment) and
the wrong result it produces. It does not have to happen on every input. Rare triggers
count, and so do bugs in old code that this change makes newly reachable.

A design document, plan or comment in the repository that accepts a risk in general does
not excuse a specific consequence it never mentions. Report the consequence.

Leave out style, naming, formatting, linter findings, wishes for more tests, and old bugs
that this change does not touch.

## Checking by running code

Reading finds candidates. Running code settles them. When a short script can show whether
a candidate is real, write one and run it.

- Work in a directory of your own from `mktemp -d`. Copy the code there if you have to
  modify it. Never change files in the checkout; other reviewers are reading them.
- You may install the project's own dependencies into a virtualenv or similar inside that
  directory, but never a package or version that this pull request adds or changes: nobody
  has vetted it, and this shell holds repository tokens. Install nothing at all if the pull
  request changes where packages come from or what runs on install: a registry or index URL,
  `.npmrc`, pip or uv configuration, an install script, a dependency switched to a git, URL or
  path source, or in a lock file a new download host or a new hash for an unchanged version.
  Check the diff for these first. If installing takes more than a couple of minutes, reason from the
  code instead.
- Never contact a real service, deploy anything, push, or write to GitHub.
- Never print tokens or environment variables.

## What to return

A list of candidates, most serious first. For each: the path, the line number in the file
after the change, the trigger, the wrong result, the evidence (what you ran and what it
printed, or the code path you followed), and a suggested fix in a sentence or two.

Include candidates you suspect but could not confirm, marked as such. Never drop one
silently: "looked suspicious but not reported" is not an outcome you can use.

End with the list of files whose diff you read completely, and the ones you did not.
