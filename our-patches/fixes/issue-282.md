# 282: opt/c with struct/dc: internal error for a value that is not the struct

Issue #282. Branch `patch/282-opt-c-struct-dc-error`. Files: `racket/collects/racket/contract/private/struct-dc.rkt`.

## Problem

`(contract (opt/c (struct/dc p [a integer?] [b string?])) 'a 1 2)` raised `blame: undefined` in place of a contract violation. In a module, such a contract doesn't compile. With a function in a field, the message named the struct `struct-name`. The code that `opt/c` generates contained two placeholder names literally.

## Patch

The generated code uses the real blame variable and the real name of the struct.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-282.rkt` | does not compile | all 8 pass |
| `contract/opt-c.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the third batch (275 to 283). Median of 7 runs and the range (`fixes/bench-issue-282.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| apply, flat fields, ns | 625 (592 to 1,131) | 613 (601 to 721) | -2.1% |
| apply, a function in a field, us | 2.91 (2.80 to 4.46) | 2.95 (2.86 to 3.20) | +1.2% |

No measurable change.

## Alternatives and tradeoffs

- **Leave `struct/dc` out of what `opt/c` optimizes.** Then `opt/c` would do nothing for such contracts.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC.
