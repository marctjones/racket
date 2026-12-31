# 100: copy-file empties a file that is copied to itself

Issue #100. Branch `patch/100-copy-file-same-file`. Files: `racket/src/rktio/rktio_fs.c`, `rktio.h`, `rktio_error.c`.

## Problem

`(copy-file "a" "a" #t)` left `a` empty, without an error. The same happened when one of the two was a link to the other. Opening the destination empties it, and only then was the source read.

## Patch

When the source is a regular file, and the destination exists and is the same file by device and inode number, `copy-file` raises an error, "source and destination are the same file". Nothing is opened for writing then. This is what `cp` does.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-100.rkt` | 12 of 15 checks fail | all 15 pass |
| `file.rktl` in Racket's suite, new cases | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-100.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| copy 100 bytes to a new file, us | 21.2 (20.7 to 21.5) | 20.8 (20.6 to 21.1) | -1.9% |
| copy 100 bytes, replacing a file, us | 189 (158 to 270) | 182 (165 to 275) | -3.6% |
| copy 10 MB, replacing a file, ms | 15.5 (14.9 to 16.5) | 15.9 (14.5 to 18.8) | +2.6% |

Replacing a file takes one more system call. It does not show in the measurements.

## Alternatives and tradeoffs

- **Do nothing and return.** The result would be right, but the caller probably meant another file.
- **Copy to a temporary file and rename it.** Protects against more, such as a full disk, but it breaks links and changes the owner of the file.
- **Tradeoff:** another program could swap the destination between the check and the opening. The check is for mistakes and does not protect against an attacker.

## Not tested

macOS, Windows, and Racket BC. On Windows the system function `CopyFile` does the copying, and this patch does not change it. The new test runs there too.
