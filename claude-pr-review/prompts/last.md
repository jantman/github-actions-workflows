
## Before you finish

This is a non-interactive CI run. Nobody will answer, and nothing will resume or notify
you: the moment you send a final message the runner is torn down and unfinished work is
lost.

- Run every agent in the foreground (`run_in_background: false`) and wait for its result.
  Do not schedule a wakeup.
- Do not end your turn with a status update such as "waiting for the security reviewer".
  If you are about to write one, there is work left, so do it.
- Writing the findings file is the last thing you do. A turn that ends without it is a
  failed run that still cost money.
