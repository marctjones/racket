# 75: `string-split`, `string-trim` and `string-replace` keep every separator

Issue #75. Branch `patch/75-string-cache-leak`. File: `racket/collects/racket/string.rkt`.

## Problem

The three functions remember the regexps that they make from a separator, in a table that should forget an entry once the separator is no longer used. For
a string without special characters the regexp keeps the string itself as its source. The entry then refers to its own key, so it is never
forgotten. A program that keeps using new separators or search strings grows by 265 to 780 bytes for each one.

## Patch

The tables are ephemeron tables now, which exist for this case: an entry whose value refers to its key doesn't keep the key alive.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/string-caches.rkt` | 3 of 6 fail: 779, 794 and 272 bytes kept per call | all pass |
| `string.rktl` in Racket's suite, with 4 new cases | 3 fail | all pass |

Racket's own suite on the patched build, Linux x86_64: all pass but two, which fail in the same way without the patches: `old-make-zo.rkt` is outdated (#147), and `tests/net` needs a name server and a package that weren't there.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine patches of this batch. Median of 5 runs and the range (`fixes/bench-string-caches.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| memory kept by string-split, new separator, bytes | 773 (773 to 780) | 0.10 (0.10 to 4.67) | -100.0% |
| memory kept by string-trim, new separator, bytes | 771 (765 to 771) | 0.10 (0.10 to 0.10) | -100.0% |
| memory kept by string-replace, new string, bytes | 265 (264 to 265) | 1.24 (0.87 to 1.57) | -99.5% |
| string-split, same separator, ns | 664 (648 to 677) | 483 (476 to 494) | -27.2% |
| string-replace, same string, ns | 617 (601 to 684) | 628 (621 to 716) | +1.8% |
| string-split, new separator, ns | 6420 (6194 to 6700) | 4655 (4492 to 4661) | -27.5% |
| string-replace, new string, ns | 2549 (2509 to 2708) | 2159 (2149 to 2199) | -15.3% |

Nothing is kept any more, and reuse of a separator is still quick. The rows for `string-split` are faster because of the patch for #65.

## Alternatives and tradeoffs

- **Copy the string for the regexp.** It also breaks the circle, at the price of a copy for each new separator.
- **No cache.** A repeated `string-split` with the same separator would make three regexps each time.
- **Tradeoff:** the garbage collector does slightly more work for an ephemeron than for a weak pair. No cost was measurable.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
