# 32: untar reads every large number as 0

Issue #32. Branch `patch/32-untar-large-numbers`. Files: `racket/collects/file/untar.rkt`.

## Problem

Tar files store a number that doesn't fit in octal digits in a binary form (base 256): sizes over 8 GB, user ids over 2,097,151, and times before 1970. `untar` always read this form as 0. The file came out empty, and its contents were read as the next headers.

That is also a security problem: a file inside such an archive could supply entries of its own, which other tools don't show.

Two smaller faults in the same file:

- An archive without the empty blocks at the end failed with an internal error, after its files were unpacked. GNU tar accepts it.
- On Windows the archive's permissions were ignored.

## Patch

- The binary form is read with all its bits and its sign. A negative size is refused.
- The end of the input counts as the end of the archive.
- On Windows the owner's permissions are used.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-32.rkt` | 6 of 10 checks fail | all 10 pass |
| `file/unpackers.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 13 fixes of the sixth batch. Median of 7 runs and the range (`fixes/bench-issue-32.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| read an archive of 200 files, ms | 1.16 (1.11 to 1.22) | 1.17 (1.12 to 1.22) | +1.1% |
| unpack 200 files, ms | 33 (31.1 to 49.9) | 34 (32.6 to 47.2) | +3.1% |

No measurable change.

## Alternatives and tradeoffs

- **Refuse the binary form.** It stops the misreading, but not the loss of large files, and `tar` on macOS and Linux writes this form.
- **Take the change made by Racket's developers.** They fixed the main fault, the binary numbers after 9.4. Their change could replace this patch, and this patch goes away when we move to a newer Racket.
- **Tradeoff:** an archive that was cut off exactly between two files is accepted without an error. GNU tar accepts such an archive too.

## Not tested

macOS, Windows, and Racket BC. The permissions on Windows are changed from reading the code only.
