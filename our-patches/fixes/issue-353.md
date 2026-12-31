# 353: contract-out: a struct with an #:auto field cannot be constructed

Issue #353. Branch `patch/353-contract-out-auto-field`. Files: `racket/collects/racket/contract/private/in-out.rkt`.

## Problem

```racket
(struct q (a [b #:auto]) #:auto-value 7)
(provide (contract-out (struct q ([a integer?] [b integer?]))))
(q 1)  ; in another module: an error, whatever the arguments are
```

The constructor of `q` takes one argument, since `#:auto` fields get their value by themselves. The contract on it expected one for each field.

## Patch

The contract on the constructor leaves out the `#:auto` fields. Racket keeps a list of them for each struct type, which the patch reads. The contracts on the accessors do not change.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-353.rkt` | 7 of 8 checks fail | all 8 pass |
| `contract/contract-out.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-353.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| construct, 2 fields, ns | 116 (110 to 241) | 113 (112 to 118) | -2.2% |
| read a field, ns | 52.2 (50.7 to 53.9) | 51.6 (50.3 to 51.8) | -1.2% |
| construct, through a value, ns | 163 (162 to 166) | 159 (157 to 168) | -2.4% |

No measurable change for a struct that worked before.

## Alternatives and tradeoffs

- **Refuse such a struct in `contract-out`** with a clear message. Simpler, but there is no reason why it should not work.
- **Tradeoff:** the value of the `#:auto` field is checked when it is read, not when the struct is made.

## Not tested

macOS, Windows, and Racket BC.
