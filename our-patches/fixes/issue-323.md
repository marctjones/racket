# 323: ten small faults in contracts and classes

Issue #323. Branch `patch/323-small-contract-faults-2`. Files: `racket/collects/racket/contract/private/arity-checking.rkt`, `racket/collects/racket/contract/private/arr-i.rkt`, `racket/collects/racket/contract/private/base.rkt`, `racket/collects/racket/contract/private/blame.rkt`, `racket/collects/racket/contract/private/ds.rkt`, `racket/collects/racket/contract/private/generate.rkt`, `racket/collects/racket/contract/private/guts.rkt`, `racket/collects/racket/private/class-internal.rkt`.

## Problem

- Comparing the contract for a complex number, such as `1+2i`, with a range raised an error from `<=`.
- `coerce-flat-contracts`, `contract-random-generate`, `class-unseal` and the selectors of `define-contract-struct` failed while they reported an error, or named the wrong function.
- `contract-exercise` failed on `->i` with keywords in another order than the alphabet, or with a keyword argument that it can't make a value for.
- A message about the arity of a method counted the object as an argument.
- `raise-blame-error` accepted a list with a number in it and then failed.
- Two syntax errors of `recursive-contract` named the wrong keyword.

## Patch

Each one is a small change where the fault is.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-323.rkt` | 16 of 19 checks fail | all 19 pass |
| `contract/make-contract.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-323.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| compare a number with a range, ns | 264 (257 to 512) | 283 (252 to 292) | +7.5% |
| coerce-flat-contracts, ns | 361 (337 to 447) | 359 (343 to 552) | -0.6% |
| raise and catch a contract error, us | 36.6 (34.9 to 47.3) | 36.6 (36.1 to 50.1) | -0.0% |
| contract-exercise, ->i with a keyword, us | 109 (105 to 115) | 109 (105 to 119) | +0.3% |

No measurable change. Comparing a number with a range shows 7%, within the range of the runs.

## Alternatives and tradeoffs

- **One branch for each fault.** They are independent and small, so they share one branch here. To send one upstream, take it out of the commit.
- **Tradeoff:** the text of these messages changes.
- **Not changed:** the issue also mentions that vector contracts say "promised a vector" where others say "promised: ...". Racket's own suite expects that text, and boxes, hash tables and lists do the same, so I left it.

## Not tested

macOS, Windows, and Racket BC.
