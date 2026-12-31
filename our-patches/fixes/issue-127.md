# 127: a .plt archive can write files outside of its folder

Issue #127. Branch `patch/127-unpack-path-escape`. Files: `racket/collects/setup/unpack.rkt`.

## Problem

`raco setup` and `raco unpack` accept `.plt` archives. A path in the archive could contain `..`, so unpacking could write or replace any file that the user may write. An archive that is cut off gave an error about `char=?`.

## Patch

Every file and folder is checked with the function that `untar` and `unzip` already use. `fold-plt-archive`, which `raco unpack` uses, refuses such paths too. A size must be a nonnegative integer, and an archive that is cut off gets the error that was meant for it.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-127.rkt` | 6 of 13 checks fail | all 13 pass |
| `pack.rktl` in Racket's suite, 6 new archives | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-127.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| unpack 200 files of 1,000 bytes, ms | 59.4 (47.7 to 80.5) | 51.7 (49.4 to 68.6) | -13.0% |
| read 200 files with fold-plt-archive, ms | 7.75 (7.26 to 9.71) | 7.76 (7.57 to 8.36) | +0.1% |

No measurable cost.

## Alternatives and tradeoffs

- **Drop the format.** It is old and seldom used, but still documented.
- **Skip bad entries and go on.** The user would not notice, and half an archive is seldom useful.
- **Tradeoff:** an archive that relied on `..` is refused. The archives that `raco pack` makes don't.
- An archive can also contain code that runs when it is unpacked. This patch does not change that, so archives still have to come from someone you trust.

## Not tested

macOS, Windows, and Racket BC. The rest of `pack.rktl` was not run, because it installs a collection into the Racket that runs it.
