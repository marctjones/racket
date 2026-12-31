# 389: object/c: local member names and repeated names

Issue #389. Branch `patch/389-object-c-local-names`. Files: `racket/collects/racket/private/classidmap.rkt`, `racket/collects/racket/private/object-c.rkt`.

## Problem

There were three faults in the code of `object/c` that combines the contracts for a repeated name.

```racket
(object/c m [n any/c])            ; syntax error if n comes from define-local-member-name
(object/c [n any/c] [m a] [m b])  ; n: unbound identifier
(object/c m [m (->m integer? any)])  ; refuses every object
```

The check for a repeated name expected identifiers, but a local member name is an expression at that point. The function that splits the list returned names and contracts in the wrong order. And a name without a contract added `#f` to the combined contract, where `#f` means "no contract" and not a contract.

## Patch

The check accepts both forms of a name. The two results are in the right order. Names without a contract don't take part when contracts are combined.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-389.rkt` | 15 of 19 checks fail | all 19 pass |
| `contract/object-contract.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-389.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| expand object/c, 1 method, us | 457 (444 to 490) | 467 (449 to 474) | +2.3% |
| expand object/c, 10 methods, ms | 1.55 (1.48 to 1.60) | 1.55 (1.48 to 1.85) | +0.5% |
| make a contract, 2 methods, us | 1.49 (1.40 to 1.54) | 1.52 (1.42 to 2.10) | +2.4% |

Compiling an `object/c` and making one don't change measurably.

## Alternatives and tradeoffs

- **Refuse repeated names.** Racket's own suite has tests for them, so they are meant to work.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC.
