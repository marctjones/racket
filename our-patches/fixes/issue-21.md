# 21: A regexp lookbehind inside a lookbehind misses matches

Issue #21. Branch `patch/21-nested-lookbehind`. Files: `racket/src/cs/schemified/regexp.scm`, `racket/src/regexp/analyze/validate.rkt`.

## Problem

`regexp-match*`, `regexp-replace*`, `regexp-split` and matching on ports keep only as much of the earlier input as the pattern can look back at. For a lookbehind inside a lookbehind that number was too small, so matches were missed.

```racket
(regexp-match* #px"(?<=(?<=ab)c)d|abc" (open-input-string "abcd"))
; '(#"abc"), should be '(#"abc" #"d")
```

## Patch

The inner lookbehind starts where the outer one does, so the two lengths are added. Before, the larger one was used.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-21.rkt` | 6 of 10 checks fail | all 10 pass |
| `racket/rx.rktl` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 13 fixes of the sixth batch. Median of 7 runs and the range (`fixes/bench-issue-21.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| make a pattern, ns | 1,792 (1,700 to 1,906) | 1,747 (1,705 to 1,850) | -2.5% |
| regexp-match* with a nested lookbehind, us | 159 (157 to 161) | 156 (155 to 238) | -1.8% |
| regexp-match* with one lookbehind, us | 156 (154 to 159) | 155 (154 to 255) | -0.4% |

No measurable change.

## Alternatives and tradeoffs

- **Work out the exact length.** The inner lookbehind can stand after some characters of the outer one, and then less is needed. The sum is never too small, and it costs a few bytes of input kept longer.
- **Tradeoff:** `regexp-max-lookbehind` gives a larger number for such patterns, which can be more than is needed.

## Not tested

macOS, Windows, and Racket BC.
