# 340: match: ... and ,@ fail in a prefab quasi-pattern

Issue #340. Branch `patch/340-match-prefab-repeat`. Files: `racket/collects/racket/match/parse-quasi.rkt`.

## Problem

```racket
(match #s(p 1 2 3) [`#s(p ,x ...) x])          ; syntax error
(match #s(p 1 2 3) [`#s(p 1 ,@(list x ...)) x])  ; no match
```

The parts of a prefab pattern were matched with the fields one by one, so the pattern had to have as many parts as the struct has fields. A repeated part breaks that rule.

## Patch

If a part is repeated or spliced, the fields are turned into a list and matched as a list pattern, after a check for the key of the struct. Vectors work the same way. Other patterns take the same path as before.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-340.rkt` | 11 of 15 checks fail | all 15 pass |
| `match/examples.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-340.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| `#s(p ,x ,y ,z), ns | 353 (327 to 683) | 401 (332 to 687) | +13.6% |
| `#s(p ,x ,y ,z), another struct, ns | 210 (195 to 401) | 204 (195 to 459) | -3.3% |
| `#s(p 1 ,x ,y), ns | 343 (332 to 393) | 340 (332 to 699) | -0.9% |

No measurable change for patterns that worked before. The first row shows 14%, but the runs vary more than that, and the code for these patterns is the same.

## Alternatives and tradeoffs

- **Always use the list.** One path in place of two, but slower for ordinary patterns.
- **Tradeoff:** none found. In the pattern, write the key of a substruct without its own number of fields, `(sub p 2)`, since the reader checks the number.

## Not tested

macOS, Windows, and Racket BC.
