# 156: write leaves a quote unescaped after some characters

Issue #156. Branch `patch/156-write-cluster-escape`. Files: `racket/src/io/print/string.rkt`.

## Problem

`write` puts a backslash before a quote or a backslash in a string. After some characters it did not. The string then ends early when it is read back, and what follows is
read as code or data.

```racket
(write "\u0D4E\" (evil 1) \u0D4E\"")   ; reads back as a short string, then (evil 1)
```

A program that writes text from outside with `write` and reads it back can be fed other data this way. `write` keeps the characters of a grapheme cluster (what a
person sees as one character) together. Fourteen characters, such as U+0D4E, form a cluster with whatever follows, a quote included.

## Patch

A cluster now ends before a quote or a backslash. The rest of the cluster rules stay, so emoji and combining marks are printed as before.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-156.rkt` | 2 of 4 checks fail | all 4 pass |
| `print.rktl` in Racket's suite, new cases with 6 characters and 3 endings | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-156.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| write, 1,000 ASCII characters, us | 21.6 (21.1 to 22.4) | 22.9 (21.9 to 30.2) | +6.2% |
| write, 1,000 quotes, us | 204 (197 to 212) | 204 (197 to 403) | +0.0% |
| write, 1,000 accented letters, us | 31.1 (30.6 to 32.7) | 33.9 (32.1 to 74.3) | +9.2% |
| write, 1,000 emoji, us | 46.1 (44.0 to 61.4) | 47.9 (45.8 to 97.6) | +3.8% |
| write, 200 clusters of 5 characters, us | 21.1 (20.6 to 49.8) | 22.9 (22.6 to 46.0) | +8.7% |

The strings with characters that are looked at one by one come out 4% to 9% slower, about 2 ns per character. The ranges overlap, but all four rows go the same way, so I take it as real.

## Alternatives and tradeoffs

- **Look only at the last character of a cluster.** Cheaper, but a quote can be followed by a combining mark in the same cluster.
- **A list of the 14 characters.** No cost for others, but it goes out of date with the next Unicode version.
- **Tradeoff:** the small cost above.

## Not tested

macOS, Windows, and Racket BC. All 1,112,064 characters were tried with a quote, a backslash, a newline and an escape character after them.
