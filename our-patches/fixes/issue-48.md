# 48: `call-with-atomic-output-file` left a moment without the file

Issue #48. Patch: branch `patch/48-atomic-output-file` (`racket/collects/racket/file.rkt` and `racket/src/rktio/rktio_fs.c`).

## Problem

On Windows, `call-with-atomic-output-file` renamed the old file away and then the new one into its place. In between, another program found no file. If the process ended there, the file was gone from its place, though its content was still in a temporary file.

## Patch

Two parts:

- `call-with-atomic-output-file` tries one direct rename first. Only if that fails does it use the two steps.
- A direct rename fails on Windows while another process has the old file open, even if that process only asks whether the file exists. For that case `rename-file-or-directory` with `exists-ok?` now asks for a POSIX rename, which Windows 10 brought. It replaces the file, and those who have the old one open keep it, as on Unix.

The first part alone wasn't enough. In the first trial another program still found no file 378 times in 11,876.

## Tests, before and after

`our-patches/tests/issue-48.rkt` saves a file 300 times while another process keeps looking for it. Windows Server 2022, plain 9.4 and patched built on the same machine:

| Racket | Without the patch, no file found | With it |
|---|---|---|
| CS | 4,950 of 20,272 looks | 0 of 11,876 |
| BC | 5,180 of 20,130 looks | 0 of 12,123 |

Replacing a file that a reader has open works before and after, and the reader still sees the old content.

A script without Racket (Python) compared the ways to rename. While another process kept looking, the plain rename failed for 45 to 229 of 1,000 saves. The POSIX rename never failed, and in none of the runs was the file missing.

The branch has a test in Racket's own suite, `filelib.rktl`.

## Performance, before and after

Medians, Racket CS:

| Operation | Without | With |
|---|---|---|
| One atomic save | 0.93 ms | 0.49 ms |
| The same with a reader that has the file open | 0.97 ms | 0.51 ms |

One rename and one temporary file less.

## Alternatives and tradeoffs

- **Trying the plain rename several times.** Works when others only look at the file, but not when one keeps it open, and it waits in between.
- **POSIX rename always, and not only when the plain one fails.** One way less, but it changes every rename. As it is, only calls that used to fail behave differently.
- **What changes for programs:** `(rename-file-or-directory a b #t)` used to fail when `b` was open elsewhere. Now it works if `b` was opened in a way that allows it, as Racket's own ports do.
- **What stays:** if another program opened the file without sharing deletion, or the file system has no POSIX rename (FAT, some network drives), the two steps are still used, with their gap.

## Not tested

FAT and network drives. The rename is done, but like before nothing forces the content to the disk first; that is issue 49.
