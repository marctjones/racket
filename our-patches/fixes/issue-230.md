# 230: a program that couldn't be started looked like one that had ended

Issue #230. Patch: branch `patch/230-start-failure` (`racket/src/rktio/rktio_process.c`).

## Problem

When Windows refuses to start a program, `subprocess` returned as usual, with a process that seemed to have ended with -1, no output and no reason. This happens in a folder that was deleted, in one whose path is longer than about 260 characters, and for a file that is no program. The reference says that `subprocess` raises an exception when a system error prevents the start.

## Patch

Keep Windows' error, close the pipes that were made for the process, and report the failure. The part of Racket that raises the exception was already there. In Racket BC the message now has the system's reason too.

## Tests, before and after

`our-patches/tests/issue-230.rkt`. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS and BC:

| Start a program | Without the patch | With it |
|---|---|---|
| in a deleted folder | status -1 | exception, "The directory name is invalid" |
| in a folder with a long path | status -1 | exception, "The directory name is invalid" |
| that is a text file named `x.exe` | status -1 | exception with Windows' reason |
| that is fine | status 0 | status 0 |

100 failed starts leave no handles open.

The branch has a test in Racket's own suite, `subprocess.rktl`.

## Performance, before and after

Starting a program, median: 19.0 ms without the patch and with it.

## Alternatives and tradeoffs

- **What changes for programs:** `system*` and the others built on `subprocess` now raise an exception where they returned `#f`. On Unix they still return `#f`, because there the program is found missing only in the new process.
- **Starting programs in a folder with a long path.** Windows can't do it, except through a short name for the folder, which many disks don't have.
- **The text.** Windows' message for a file that is no program contains `%1` where the name belongs. Racket shows it as it is.

## Not tested

Running out of memory or processes.
