# 19: regexps with conditionals or lookahead give wrong positions

Issue #19. Branch `patch/19-regexp-backtrack`. Files: `racket/src/regexp/parse/ast.rkt`, `analyze/convert.rkt`.

## Problem

Some patterns missed matches or reported positions that are negative.

```racket
(regexp-match-positions #px#"^(?:(?(?=a)ab|c))*([^abc])" ...) ; ((0 . 0) (-1 . 0))
(regexp-match-positions #px"^(?:(?=(.))a)*ab" "aab")          ; group 1 is (1 . 2), should be (0 . 1)
```

A repeat whose body always matches the same length is matched without remembering each step, and steps back by that length. This is right only if a step has no
other effect. Racket decided that by asking whether the parts of the body need backtracking. Three answers were wrong. A conditional can match different lengths in its branches.
A lookahead or lookbehind with a group sets that group, which has to be undone. A cut (`(?>...)`) was judged by its form before conversion to bytes, so a character of several bytes counted as one.

The same fault was reported a second time as #20, for a pattern that is matched on bytes. This patch fixes it too, and its test has that case.

## Patch

A conditional always counts as needing backtracking, and so does a lookahead or lookbehind that contains a group. A cut is judged by its converted form.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-19.rkt` | 5 of 5 checks fail, then it stops with an error | all 6 pass |
| `rx.rktl` in Racket's suite, 4 new cases | 2 fail | pass |
| 18,000 random patterns compared with Python's `re` | same differences in both: all from `$` before a last newline, which Python treats differently, and one pattern that Racket refuses | same |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-19.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| a*b, 10,000 characters, us | 38.3 (36.4 to 74.2) | 34.7 (33.7 to 38.4) | -9.3% |
| (?:a\|b)*, 10,000 characters, us | 20.2 (19.0 to 42.3) | 19.9 (19.4 to 21.7) | -1.5% |
| lookahead without a group in a repeat, us | 126 (121 to 282) | 122 (115 to 135) | -2.7% |
| lookahead with a group in a repeat, us | 579 (500 to 1,148) | 1,525 (1,362 to 2,057) | +163.3% |
| conditional in a repeat, us | 173 (170 to 400) | 786 (724 to 829) | +354.4% |
| cut in a repeat, us | 107 (102 to 241) | 98.9 (95.2 to 102) | -7.7% |
| word boundaries, 2,000 matches, ms | 2.22 (2.04 to 3.75) | 1.99 (1.89 to 2.14) | -10.6% |
| compile a pattern, us | 2.11 (1.91 to 3.66) | 2.02 (1.91 to 2.89) | -4.0% |

Two kinds of pattern get slower, and these are the ones that were wrong: a repeated conditional takes 4.5 times as long, and a repeated lookahead with a group 2.6 times.
They now remember each step, 80 to 150 ns per character. Other patterns show no measurable difference.

## Alternatives and tradeoffs

- **Keep the fast way where it is safe,** for example for a conditional whose branches have the same length and no groups. It would win back most of the speed for patterns that are rare. It needs length information that is worked out in a later step.
- **Step back by length and compute the groups again.** Complicated, and slow in other cases.
- **Tradeoff:** the slower patterns above. They also use memory for each step of a long repeat, as other general repeats do.

## Not tested

macOS, Windows, and Racket BC. Racket BC has the same source, but its generated file was not made again.
