# 99: copy-file hangs when it cannot set permissions

Issue #99. Branch `patch/99-copy-file-permissions-error`. Files: `racket/src/rktio/rktio_fs.c`, `racket/src/io/file/main.rkt`.

## Problem

When the destination exists, can be written, and belongs to another user, `copy-file` copied the contents and then never returned. It used a whole processor, and only SIGKILL ended the process.

The issue blamed a lock. That was half of it. The call that sets the permissions is repeated when a signal interrupts it. The test was the wrong way round, so it was repeated on every error *except* that one, without end. Behind it was the
second fault, an error branch that kept a lock.

## Patch

The loop repeats only after an interruption. The error branch releases the lock, and the caller frees the state of the copy.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-99.rkt` | 4 of 4 checks fail | all 4 pass |
| `file.rktl` in Racket's suite, new cases (Linux only) | never ends | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-99.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| copy 100 bytes to a new file, us | 21.3 (20.8 to 21.7) | 20.7 (20.5 to 21.5) | -2.6% |
| copy 100 bytes, replacing a file, us | 163 (148 to 187) | 174 (157 to 206) | +6.3% |
| copy 10 MB, replacing a file, ms | 15.2 (14.4 to 16.1) | 15.1 (14.5 to 16.4) | -0.5% |

No measurable cost.

## Alternatives and tradeoffs

- **Ignore the failure,** as the contents are there. `cp` without `-p` never sets permissions on an existing file. But Racket documents that `copy-file` does, so a program should learn that it did not happen.
- **Tradeoff:** a program that hung now gets an exception, after the contents have been replaced.

## Not tested

macOS, Windows, and Racket BC.
