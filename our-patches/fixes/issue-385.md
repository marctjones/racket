# 385: opt/c: listof and cons/c are never optimized, and a recursive contract does not end

Issue #385. Branch `patch/385-opt-c-lists`. Files: `racket/collects/racket/contract/private/list.rkt`, `racket/collects/racket/contract/private/opt.rkt`, `racket/collects/racket/contract/private/opters.rkt`.

## Problem

`opt/c` has special code for `listof`, `non-empty-listof` and `cons/c`, but it was never used. The file that registers the code doesn't import those three names, so it was registered under names that mean nothing.

It is more than lost speed. A contract that refers to itself through a pair never finished:

```racket
(define-opt/c (ints/c) (or/c null? (cons/c integer? (ints/c))))
(ints/c)   ; runs until memory is full
```

`opt/c` handles a call to the function itself only inside a contract that it knows. Inside an unknown one, the call is run at once, and it calls itself again.

Two names were wrong too. The name of a `define-opt/c` contract was a procedure, which showed up in error messages, and `(opt/c (>=/c n))` was called `(>=/c n)` instead of `(>=/c 10)`.

## Patch

- `opters.rkt` now requires `list.rkt`, so the code is found.
- That code had never run, so it needed work. A list or pair that passes is returned as it is, not copied, and the messages for something that isn't a list are those of the ordinary contracts.
- The code is used in two cases: when all the contracts inside are known to be flat, or when there is a call to the `define-opt/c` function that is being defined. In other cases the ordinary contract is made, as before.
- The message for a failed predicate now has the value (`produced: ...`), which `opt/c` left out.
- The two names are the names of the contracts.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-385.rkt` | 14 of 60 checks fail | all 60 pass |
| `contract/define-opt-c.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the fifth batch. Median of 7 runs and the range (`fixes/bench-issue-385.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| make (listof integer?), ns | 288 (256 to 302) | 26.6 (24.2 to 27.9) | -90.8% |
| check a list of 100 integers, us | 1.09 (1.05 to 1.19) | 1.07 (1.01 to 1.12) | -2.5% |
| check a list of 100 pairs, us | 1.80 (1.75 to 1.92) | 1.05 (1.02 to 1.10) | -41.5% |
| check a pair, ns | 542 (518 to 570) | 610 (574 to 697) | +12.4% |
| predicate, list of 100 pairs, us | 10.1 (9.54 to 12.2) | 0.26 (0.26 to 0.26) | -97.5% |
| a list of 2 functions (not changed), us | 3.33 (3.20 to 3.46) | 3.34 (3.31 to 3.86) | +0.2% |

Making the contract is 11 times as fast, and using it as a predicate on 100 pairs 39 times as fast. Applying it to a list of 100 pairs takes 41% less. A list of plain integers takes the same, and a single pair about 12% more (70 ns). A list of functions is not changed.

## Alternatives and tradeoffs

- **Use the code for every list and pair.** The first version did. A test in Racket's suite showed the fault: `(opt/c (cons/c p integer?))` with a predicate `p` that `opt/c` doesn't know was no longer a flat contract. Programs may depend on that.
- **Only fix the import.** Then lists that pass would be copied, and messages would get worse than they are now.
- **Tradeoff:** a recursive contract through `cons/c` or `listof` copies the pairs that it checks, as `opt/c` can't know that it is flat. It never finished before, so no working program changes.
- **Tradeoff:** more code runs that was unused until now. Racket's contract tests help here: they repeat most of their cases with `opt/c`.
- **Tradeoff:** the first line of a message for an `or/c` inside a list differs from the ordinary one ("none of the branches of the or/c matched").
- **Not fixed:** a `define-opt/c` function that calls itself inside a contract that `opt/c` doesn't know, such as `vectorof`, still doesn't finish.
- `contract-stronger?` on `opt/c` contracts still says #f every time. That is safe.

## Not tested

macOS, Windows, and Racket BC.
