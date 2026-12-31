# 322: flat-named-contract: a new name changes the comparison or is lost

Issue #322. Branch `patch/322-flat-named-contract-rename`. Files: `racket/collects/racket/contract/private/guts.rkt`.

## Problem

```racket
((flat-named-contract 'outer (flat-named-contract 'inner "abc")) (string-copy "abc"))  ; #f, should be #t
(contract-name (flat-named-contract 'n string?))                                       ; 'string?, should be 'n
```

The first one made a contract that compares with `eq?`, where the original one used `equal?`. The second one happened with `string?`, `null`, `#t` and other common values, for which Racket has one shared contract each. The new name was dropped.

## Patch

Renaming keeps the way to compare. For a value with a shared contract, a new contract is made when a name is given.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-322.rkt` | 18 of 46 checks fail | all 46 pass |
| `contract/flat-contracts.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-322.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| name string?, ns | 21.2 (20.4 to 40.7) | 47.2 (43.3 to 79.1) | +123.0% |
| name another predicate, ns | 222 (214 to 295) | 258 (248 to 340) | +16.3% |
| check a string that was named twice, ns | 29.9 (28.4 to 57.4) | 52.8 (50.7 to 79.0) | +76.5% |
| check a named string?, ns | 27.3 (25.5 to 54.2) | 26.5 (25.2 to 39.1) | -2.8% |
| coerce string? without a name (->), ns | 131 (119 to 252) | 130 (122 to 164) | -0.6% |

Giving a name to `string?` takes 26 ns more, since a new contract is made. For other predicates it is about 35 ns more, to look for a shared contract first. Checking a string that was named twice takes 23 ns more, since it now uses `equal?`, which is the fix. Contracts without a new name don't change.

## Alternatives and tradeoffs

- **Copy the shared contract and change its name.** Shorter, but some of the shared contracts are of kinds that can't be copied that way.
- **Tradeoff:** a renamed `string?` has to be made each time, where it was shared before.

## Not tested

macOS, Windows, and Racket BC.
