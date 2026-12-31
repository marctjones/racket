# 64: regexps take twice as long on strings of 64 characters or more

Issue #64. Branch `patch/64-regexp-string-chunks`. Files: `racket/src/regexp/match/lazy-bytes.rkt`, `main.rkt`.

## Problem

The matcher works on bytes. A string of up to 63 characters is converted at once. A longer one was opened as a port, and the matcher read the port piece by piece. That avoids
converting a long string whose match is at the start, but the port costs more than the match.

## Patch

The matcher still converts a long string in pieces, now directly from the string. The first piece has 64 characters, and each piece is twice as large as the last, up to 4096.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/regexp-long-string.rkt`: a string of 70 characters against one of 60, and random patterns compared with byte strings | fails: 2.4 times as long | passes |
| `rx.rktl` in Racket's suite, with 288 new cases around the ends of the pieces | all pass: they check results, since the gain in time is too small for a safe limit | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first batch and these eleven. Median of 5 runs and the range (`fixes/bench-regexp-long-string.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| regexp-match?, 60 characters, ns | 345 (295 to 369) | 291 (286 to 435) | -15.5% |
| regexp-match?, 70 characters, ns | 702 (658 to 1047) | 306 (303 to 510) | -56.4% |
| regexp-match, 10,000 characters, match near the start, ns | 697 (690 to 1060) | 364 (356 to 530) | -47.7% |
| regexp-match?, 10,000 characters, match at the end, ns | 151369 (147396 to 153879) | 92334 (91948 to 159172) | -39.0% |
| regexp-split, 20,000 words, ms | 18.1 (17.9 to 18.2) | 11.3 (10.8 to 15.7) | -37.8% |
| regexp-replace*, 20,000 words, ms | 21.5 (21.4 to 21.7) | 13.6 (13.4 to 18.5) | -36.8% |

Strings of 64 characters or more now cost about as much as shorter ones. The first row doesn't go through the changed code.

## Alternatives and tradeoffs

- **Convert the whole string at once.** Simpler. A pattern that matches at the start of a string of a million characters would then pay for all of them.
- **A higher limit than 64.** It moves the step instead of removing it.
- **Tradeoff:** one more kind of input in the matcher. `regexp-match` with an output port still uses the old way.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
