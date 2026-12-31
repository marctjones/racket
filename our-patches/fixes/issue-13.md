# 13: tcp-accept: running out of file descriptors ends the process

Issue #13. Branch `patch/13-tcp-accept-error`. Files: `racket/src/io/network/tcp-accept.rkt`.

## Problem

When the system refuses to accept a connection, for example because the process has no file descriptors left, `tcp-accept` raises an exception as it should.
The process then ends at the next thread switch with "attempt to deschedule the current thread in atomic mode". A program can't catch that. Anyone who can open
enough connections to a server can stop it.

The error branch took a lock a second time instead of releasing it.

## Patch

The branch releases the lock. One word changes.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-13.rkt` | 2 of 3 checks fail | all 3 pass |
| `file.rktl` in Racket's suite, a new case with a second Racket that may open 64 files | 3 failures; the second Racket ends with status 1 | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-13.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| connect, accept and close, us | 128 (120 to 130) | 126 (122 to 141) | -1.2% |

No measurable cost. The changed branch runs only on an error.

## Alternatives and tradeoffs

- **Restructure the function** so that the lock is released in one place. It would prevent this kind of mistake, but it is a larger change to code that three functions share.
- **Tradeoff:** none. After the fix a server that catches the exception should wait before it accepts again, or it repeats the error in a loop until a descriptor is free.

## Not tested

macOS, Windows, and Racket BC. Racket BC has its own C code for this, which was not looked at. The test uses `ulimit` and skips Windows.
