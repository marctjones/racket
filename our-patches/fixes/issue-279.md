# 279: contract-random-generate makes wrong values for struct/dc and functions with keywords

Issue #279. Branch `patch/279-random-generate-struct-dc-keywords`. Files: `racket/collects/racket/contract/private/struct-dc.rkt`, `racket/collects/racket/contract/private/arrow-val-first.rkt`.

## Problem

```racket
(contract-random-generate (struct/dc p [b string?] [a integer?]))  ; the string ends up in a
(contract-random-generate (struct/dc p [a integer?]))              ; arity error from p
(contract-random-generate (-> #:x integer? integer?))              ; a function that doesn't accept #:x
```

`struct/dc` passed its values to the constructor in the order of the clauses, also when a field had no clause. Generated functions ignored keywords. And a function that must return a value found in a struct argument stopped with an internal error, because the values in the struct were promised but never kept.

## Patch

The call to the constructor is written when the contract is compiled, where the order of the fields is known. If a field has no clause, or is an `#:auto` field, `contract-random-generate` reports that it can't make a value. Generated functions accept the keywords of their contract. The values of the fields are kept when a struct is tried out.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-279.rkt` | 8 of 13 checks fail | all 13 pass |
| `contract/random-generate.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the third batch (275 to 283). Median of 7 runs and the range (`fixes/bench-issue-279.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| make a contract for a struct, ns | 567 (558 to 587) | 584 (555 to 1,028) | +3.0% |
| random struct, us | 37.1 (35.4 to 45.0) | 36.5 (35.3 to 37.2) | -1.7% |
| random function, us | 3.27 (3.15 to 5.86) | 3.33 (3.21 to 3.53) | +1.8% |
| call a random function, us | 179 (165 to 250) | 178 (170 to 192) | -0.9% |

No measurable change.

## Alternatives and tradeoffs

- **Use a random value of any kind for a field without a clause.** Generates more, but a struct can have a guard that refuses it.
- **Tradeoff:** a struct with a field that has no clause now gives "can't generate" in place of an arity error.

## Not tested

macOS, Windows, and Racket BC.
