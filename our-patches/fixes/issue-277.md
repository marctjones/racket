# 277: struct/dc checks #:inv with the wrong field values when a field is changed

Issue #277. Branch `patch/277-struct-dc-invariant-change`. Files: `racket/collects/racket/contract/private/struct-dc.rkt`.

## Problem

```racket
(struct s ([a #:mutable] [b #:mutable] [c #:mutable]))
(define v (contract (struct/dc s [a integer?] [b integer?] [c any/c] #:inv (a b) (< a b)) (s 1 5 0) 'pos 'neg))
(set-s-a! v 3)   ; refused with "a: 3, b: 1", although b is 5
```

There were three faults in the check after a change. It read the other fields with the accessor of the changed field, so they all had its old value. It passed the values in the order written after `#:inv`, while the invariant expects them sorted. And it passed only the fields named there, while the invariant also takes every
other field that a contract depends on. So valid changes were refused, and from reading, invalid ones could pass.

## Patch

The accessors are kept in the order that the invariant expects, all of them, and each value is read with its own accessor.

The contract on the changed field is now checked before the invariant, and the invariant sees the result. Before, a value of the wrong kind reached the invariant, which could fail with an error of its own.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-277.rkt` | 6 of 10 checks fail, then it stops with an error | all 17 pass |
| `contract/struct-dc.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the third batch (275 to 283). Median of 7 runs and the range (`fixes/bench-issue-277.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| change a field in the invariant, ns | 179 (174 to 181) | 219 (214 to 233) | +22.4% |
| change a field outside of it, ns | 61.4 (60.2 to 63.7) | 63.2 (60.4 to 124) | +3.0% |
| apply the contract, us | 18.2 (17.8 to 18.3) | 17.8 (17.7 to 19.7) | -1.9% |
| make the contract, ns | 987 (931 to 1,410) | 980 (967 to 1,181) | -0.7% |

Changing a field that the invariant uses costs 22% more (40 ns), since the invariant now also gets the checked value of the changed field. Making and applying the contract do not change measurably.

## Alternatives and tradeoffs

- **Check the invariant only when the whole value is contracted,** not at each change. Cheaper, but the documentation promises the check at each change.
- **Tradeoff:** each change must keep the invariant, so the order can matter. To go from `(1, 5)` to `(7, 9)` a program must set `b` first. That is by design.

## Not tested

macOS, Windows, and Racket BC.
