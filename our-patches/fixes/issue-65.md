# 65: `string-trim` takes quadratic time on spaces inside a string

Issue #65. Branch `patch/65-string-trim-scan`. File: `racket/collects/racket/string.rkt`.

## Problem

To find whitespace at the end, `string-trim` used the regexp `\s+$`, which is tried at every position. At each space inside the string it reads to the end of
that run of spaces, so a run of n spaces costs n² steps. 16,000 spaces between two words took about a second, and input from outside can contain that.
The same goes for a separator given as a string with `#:repeat? #t`, and for the trimming that `string-split` does.

## Patch

Whitespace, and a separator given as a string, are now looked for from each end directly. A regexp separator and an empty string go the old way, and so do bad
arguments, so the error messages stay.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/string-trim.rkt`: 30,000 spaces or commas inside, and 60,000 random calls compared with the old regexps | fails: about 3.8 s for each | passes |
| `string.rktl` in Racket's suite, with 11 new cases | the time limit fails (7.5 s, limit 1 s) | all pass |

Racket's own suite on the patched build, Linux x86_64: all pass but two, which fail in the same way without the patches: `old-make-zo.rkt` is outdated (#147), and `tests/net` needs a name server and a package that weren't there.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine patches of this batch. Median of 5 runs and the range (`fixes/bench-string-trim.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| "  hello  ", ns | 368 (367 to 645) | 29.2 (28.5 to 30.0) | -92.1% |
| nothing to trim, 5 characters, ns | 201 (199 to 219) | 10.4 (10.3 to 10.6) | -94.8% |
| ",,hello,," with ",", ns | 369 (366 to 385) | 32.8 (31.4 to 33.9) | -91.1% |
| the same, repeat, ns | 388 (380 to 400) | 49.8 (48.6 to 51.5) | -87.2% |
| a regexp as the separator, ns | 364 (361 to 599) | 360 (358 to 363) | -1.0% |
| string-split with ",", ns | 670 (666 to 1141) | 491 (488 to 495) | -26.8% |
| 16,000 spaces inside, ms | 1067 (1048 to 1072) | 0.00 (0.00 to 0.00) | -100.0% |
| 16,000 spaces at the start, ms | 1074 (1053 to 1079) | 0.05 (0.04 to 0.07) | -100.0% |

Common calls are 8 to 19 times faster as well. `string-split` with a separator gains because it trims first.

## Alternatives and tradeoffs

- **Search for the regexp from the end.** Racket's regexps can't do that.
- **Keep the regexp and only scan for whitespace.** Fewer lines, but `#:repeat? #t` with a string would keep the fault.
- **Tradeoff:** two ways to trim in one function, and about 50 more lines to carry. A separator given as a regexp can still be slow.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
