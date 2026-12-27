Review the documentation changes in pull request @@PR@@ in @@REPO@@. Only documents
changed since the last full review (or in the whole pull request, if there was none), so
this is a single pass that you do yourself, without reviewer agents.

`.claude-review/rules.md` says how to read the diff and what counts as a finding.
`.claude-review/scope.txt` lists the files to review. Read their whole diff. Check
commands, paths, names, numbers and described behaviour against the code in this checkout,
and report anything that is wrong, contradicts another document, or would do harm if
followed. Leave out wording and style.

`.claude-review/earlier.json` holds the reviews and inline comments already posted on this
pull request. Leave out a finding that is already there.

Then write the findings file described below. Its "unread" and "generated" lists cover only
the files in `.claude-review/scope.txt`.
