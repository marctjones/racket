# 69: `hash-keys` is about five times slower than `hash-values`

Issue #69. Branch `patch/69-hash-keys`. File: `racket/collects/racket/private/hash.rkt`.

## Problem

`hash-values` goes through the table in one pass with `hash-map`. `hash-keys` asked for one position after the other, and each step has to find its place again.

## Patch

`hash-keys` uses `hash-map` too, except for a table with an impersonator or chaperone. There `hash-map` would also call the program's procedure for values,
which `hash-keys` must not do.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/hash-keys.rkt` | fails: 6.3 times as long as `hash-values`, and another order | passes |
| `hash.rktl` in Racket's suite, with 7 new cases | 2 fail | all pass |

Racket's own suite on the patched build, Linux x86_64: all pass but two, which fail in the same way without the patches: `old-make-zo.rkt` is outdated (#147), and `tests/net` needs a name server and a package that weren't there.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine patches of this batch. Median of 5 runs and the range (`fixes/bench-hash-keys.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 2 keys, immutable, ns | 26.7 (26.1 to 27.6) | 29.2 (28.9 to 29.7) | +9.7% |
| 10,000 keys, immutable, ms | 0.55 (0.55 to 0.56) | 0.09 (0.09 to 0.10) | -82.8% |
| 10,000 keys, mutable, ms | 0.49 (0.49 to 0.52) | 0.07 (0.07 to 0.07) | -85.9% |
| 10,000 keys, chaperone, ms | 0.65 (0.64 to 0.66) | 0.63 (0.62 to 0.63) | -2.4% |

Five to seven times faster for large tables. The check for an impersonator costs about 3 ns, which shows only for tables of a few keys.

## Alternatives and tradeoffs

- **Make stepping through positions faster.** It would help `in-hash-keys` as well, and is a larger change in the runtime.
- **Tradeoff:** keys of an immutable table come in another order than before. The order was never promised, but output that depended on it changes. The new order is
  that of `hash-values`, which it wasn't before.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
