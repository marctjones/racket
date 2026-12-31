# 76: `regexp-split` and `regexp-match*` keep every pattern that can match an empty string

Issue #76. Branch `patch/76-regexp-table-leak`. File: `racket/collects/racket/private/string.rkt`.

## Problem

For a pattern that can match an empty string, such as `x*`, these functions use a variant that can't. They keep the variants in a table, and nothing was ever
removed from it. A program that makes such patterns while it runs grows by about 800 bytes for each.

## Patch

The table is weak and its key is the pattern itself. An entry goes away with its pattern.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/regexp-caches.rkt` | 3 of 9 fail: 667 to 817 bytes kept per call | all pass |
| `rx.rktl` in Racket's suite, with 2 new cases | 1 fails | all pass |

Racket's own suite on the patched build, Linux x86_64: all pass but two, which fail in the same way without the patches: `old-make-zo.rkt` is outdated (#147), and `tests/net` needs a name server and a package that weren't there.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine patches of this batch. Median of 5 runs and the range (`fixes/bench-regexp-caches.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| memory kept by regexp-split, new pattern, bytes | 798 (798 to 798) | 0.10 (0.10 to 2.77) | -100.0% |
| memory kept by regexp-match*, new pattern, bytes | 799 (799 to 799) | 4.89 (0.10 to 4.91) | -99.4% |
| regexp-split, same pattern, ns | 1727 (1685 to 1756) | 1337 (1325 to 2048) | -22.6% |
| regexp-split, new pattern, ns | 8393 (8341 to 8805) | 6103 (6041 to 9779) | -27.3% |

Nothing is kept, and looking up a known pattern no longer makes a pair for the key.

## Alternatives and tradeoffs

- **Keep a fixed number of variants.** It also bounds the memory, and needs code to choose what goes.
- **Keep the variant in the regexp itself.** Fastest, but it changes the core of the regexp library.
- **Tradeoff:** a pattern given as a string that the program drops between calls has its variant made again.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
