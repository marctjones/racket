# 138: a Windows process that ended with 259 looked as if it still ran

Issue #138. Patch: branch `patch/138-exit-code-259` (`racket/src/rktio/rktio_process.c`).

## Problem

Windows gives the exit code of a process that still runs as 259. A process can also end with 259. Racket couldn't tell the two apart: `subprocess-status` stayed `'running`, and waiting for the process never ended and kept a processor busy.

## Patch

If the code is 259, ask Windows whether the process has ended (`WaitForSingleObject` without waiting). If it has, read the code again, because it may have ended between the two questions.

## Tests, before and after

`our-patches/tests/issue-138.rkt`. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS and BC:

| Case | Without the patch | With it |
|---|---|---|
| Wait for a process that ends with 259 | never ends | ends |
| Its status | `'running` | 259 |
| Status of one that ends with 0 or 7, still runs, or is killed | right | right |

The branch has a test in Racket's own suite, `subprocess.rktl`.

## Performance, before and after

`subprocess-status` of a process that runs, median: 0.31 µs without the patch, 0.51 µs with it. That is the second question. It isn't asked for a process that has ended.

## Alternatives and tradeoffs

- **Asking only whether the process has ended.** One question while it runs, two after. Needs a handle with the right to wait, which one from `shell-execute` might not have. The patch falls back on the old answer there.

## Not tested

Processes started by `shell-execute`.
