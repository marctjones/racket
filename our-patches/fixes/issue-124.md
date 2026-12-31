# 124: a lazily checked treelist breaks when it is appended to another

Issue #124. Branch `patch/124-treelist-prepend`. File: `racket/collects/racket/contract/private/treelist.rkt`.

## Problem

`(treelist/c integer? #:lazy? #t)` checks an element only when it is read. It keeps a second treelist of marks, one for each element:
`#t` for "still to check", `#f` for "nothing to check". When another list is put in front, as many `#f` marks have to go in front of the marks.
The code took the length of the wrong list, so the marks no longer lined up unless both lists had the same length.

```racket
(define (lazy l) (contract (treelist/c integer? #:lazy? #t #:flat? #f) l 'pos 'neg))
(treelist-ref (treelist-append (treelist 'x 'y 'z) (lazy (treelist 9))) 3) ; an internal error, should be 9
(treelist-ref (treelist-append (treelist 'x) (lazy (treelist "bad" 2 3))) 1) ; "bad", should be a contract error
```

The second is worse than the issue says: a wrong element gets past the contract without a word. The existing test of this case uses two
lists of 3 elements, where the mistake doesn't show.

## Patch

`(treelist-length tl1)`, the list that goes in front, in place of `(treelist-length tl2)`.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-124.rkt`, also with all lengths up to 5 | 3 of 4 checks fail | all 4 pass |
| `treelist.rkt` in Racket's contract tests, with 2 new cases | stops with an error at the first new case | all pass |

All 76 files of Racket's contract tests give the same result with and without the four patches 25, 122, 124 and 125 together. Three files report failures in both, and `all.rkt` was stopped after 60 s in both.

## Performance, before and after

Linux x86_64, 4 shared cores, the official 9.4 build with and without this patch. Median of 7 runs and the range (`fixes/bench-issue-124.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| put 3 elements in front of 1000, ns | 2466 (2406 to 2707) | 1504 (1458 to 1922) | -39.0% |
| put 1000 elements in front of 1000, ns | 2912 (2802 to 3025) | 2921 (2814 to 3492) | +0.3% |

The first is faster because it makes 3 marks and no longer 1000.

## Alternatives and tradeoffs

- **Copy and check the list at once when it is appended.** Simple, but gives up what `#:lazy?` is for.
- **Tradeoff:** a program that passed wrong elements unnoticed now gets the contract error it should have had.

## Not tested

macOS, Windows, Racket BC, a full `raco setup`, and Racket's current development source. The patch was put on the official Racket 9.4 build
for Linux x86_64; Racket was not built from source.
