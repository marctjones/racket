# 122: `box/c` checks an immutable box against the contract for writing

Issue #122. Branch `patch/122-box-read-contract`. File: `racket/collects/racket/contract/private/box.rkt`.

## Problem

`(box/c in-c c)` takes a contract for what is put into the box and one for what is in it. The Reference says that the content must match `c`, the second.
For an immutable box with flat contracts, the first was checked instead.

```racket
(contract (box/c any/c integer? #:immutable #t) (box-immutable "x") 'pos 'neg) ; accepted, should be refused
(contract (box/c integer? any/c #:immutable #t) (box-immutable "x") 'pos 'neg) ; refused, should be accepted
```

With one argument, as in `(box/c integer? #:immutable #t)`, both contracts are the same and nothing goes wrong, which is why it could stay unnoticed.

## Patch

The projection of the flat version uses `base-box/c-content-r` (reading) in place of `base-box/c-content-w` (writing).
The contract's own predicate, `box/c-first-order` in the same file, already did.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-122.rkt` | 3 of 3 checks fail | all 3 pass |
| `box.rkt` in Racket's contract tests, with 2 new cases | both new cases fail | all pass |

All 76 files of Racket's contract tests give the same result with and without the four patches 25, 122, 124 and 125 together. Three files report failures in both, and `all.rkt` was stopped after 60 s in both.

## Performance, before and after

Linux x86_64, 4 shared cores, the official 9.4 build with and without this patch. Median of 7 runs and the range (`fixes/bench-issue-122.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| contract an immutable box, ns | 487 (457 to 502) | 479 (435 to 503) | -1.7% |

No measurable difference.

## Alternatives and tradeoffs

- **Check both contracts.** Stricter than the documentation, and an immutable box can't be written to.
- **Tradeoff:** a program that gives two different contracts for an immutable box can now be refused, or accepted, where it was not before. The
  Reference describes the new behaviour. `#:flat? #t` uses the same code, so it changes for mutable boxes too.

## Not tested

macOS, Windows, Racket BC, a full `raco setup`, and Racket's current development source. The patch was put on the official Racket 9.4 build
for Linux x86_64; Racket was not built from source.
