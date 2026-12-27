
## The findings file

Post nothing to GitHub yourself: no comments, no reviews. A later step of this workflow
turns the file below into one GitHub review, so anything you post is a duplicate.

As the very last thing you do, use the Write tool to write this exact path:

    @@FINDINGS_FILE@@

It must be valid JSON in this shape:

    {
      "summary": "<markdown, 1-3 sentences: what the pull request does and the bottom line>",
      "findings": [
        {
          "path": "<repo-relative path, exactly as in the diff>",
          "line": <line number in the file AFTER the change>,
          "start_line": <optional, for a multi-line finding; less than "line">,
          "severity": "high" | "medium" | "low",
          "status": "confirmed" | "unconfirmed",
          "body": "<markdown: a bold one-line title, the trigger, the wrong result, the fix>"
        }
      ],
      "unread": ["<path of each changed code, configuration or document file whose diff nobody read completely>"],
      "generated": ["<path of each unread file that is generated, vendored, captured data, a lock file or binary>"]
    }

- "severity" decides where a finding is shown. High and medium become inline comments; low
  ones are listed together, folded, in the review body.
  - **high**: loses or corrupts data, opens a security hole someone could really use, or
    breaks the main thing the change is for.
  - **medium**: a wrong result, crash or false alarm in use that will plausibly happen.
  - **low**: real, but rare, cosmetic, easy to recover from, or only a mismatch between a
    document and the code. Hardening with no known way to exploit it is low at most.
  Anything that lets somebody who should not be able to read, change or delete data do so is
  medium at least, even when it needs a guess, a visit to a hostile page, or access to the
  local network. So is a protection this change removed.
  Judge the rest by what happens to the people using it. When half of your findings are high, you
  are rating too high.
- Put the most serious finding first. "findings", "unread" and "generated" are always
  present; use [] when there are none.
- "line" is a number, on a line the diff adds or changes, never a deleted one. GitHub
  rejects the whole review when one comment sits anywhere else. If a finding has no such
  line, leave "line" out and it will be listed in the review body.
- GitHub counts lines in the pull request's own branch, `HEAD^2`, not in the merge commit
  that is checked out. Where `git diff --stat HEAD^2 HEAD -- <path>` shows a difference,
  look the line up in `git show HEAD^2:<path>` and give that number.
- Keep each body short. For an unconfirmed finding, say what is uncertain. Include a
  suggestion block only when committing it fixes the problem completely.
