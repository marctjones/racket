# 63: a regexp takes quadratic time on a long string that lacks what it needs

Issue #63. Branch `patch/63-regexp-needed-text`. Files: `racket/src/regexp/match/main.rkt`, `search.rkt`.

## Problem

For a pattern with something repeated in it, Racket works out a text that every match must contain, such as `b` for `a*b`, and looks for it
before it tries to match. It does so for byte strings and for strings of up to 63 characters. A string of 64 or more is converted to bytes piece by
piece, and there the check was skipped. Without a `b`, `a*b` is then tried from every position and reads to the end each time.

```racket
(regexp-match? #rx"a*b" (make-string 8000 #\a)) ; 275 ms, and four times that for twice the length
```

Anyone who can choose the string can make a program slow this way.

## Patch

The whole string is in memory already, so the check now runs on it directly, before the conversion. `string-has-must-string?` compares the bytes that
each character would have, without making them, so its answer is the one for a byte string. It starts earlier by the length of the longest
lookbehind, and is left out when a prefix could supply the text. A refused string still goes to the output port, if one was given.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/regexp-needed-text.rkt`: five patterns on 30,000 characters, and 20,000 random patterns on random strings compared with byte strings | fails: about 3.8 s for each of the five | passes |
| `rx.rktl` in Racket's suite, with 12 new cases | the time limit fails (16 s, limit 1 s) | all pass |

Racket's own suite on the patched build, Linux x86_64: all pass but two, which fail in the same way without the patches: `old-make-zo.rkt` is outdated (#147), and `tests/net` needs a name server and a package that weren't there.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine patches of this batch. Median of 5 runs and the range (`fixes/bench-regexp-needed-text.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| needed text is missing, 63 characters, ns | 312 (306 to 315) | 302 (301 to 307) | -3.4% |
| needed text is missing, 64 characters, ms | 0.03 (0.03 to 0.03) | 0.00 (0.00 to 0.00) | -98.7% |
| needed text is missing, 8000 characters, ms | 275 (274 to 277) | 0.03 (0.02 to 0.03) | -100.0% |
| needed text at the start of 103, ns | 645 (643 to 659) | 686 (680 to 694) | +6.2% |
| needed text after 8000, ns | 105675 (103450 to 108699) | 118063 (113782 to 124536) | +11.7% |
| no text needed, 100 characters, ns | 1783 (1760 to 1805) | 1848 (1828 to 2616) | +3.7% |
| all of 10,000 matches with a needed text, ms | 8.59 (8.46 to 8.83) | 9.75 (9.40 to 17.2) | +13.5% |
| split on spaces, ms | 9.71 (9.56 to 9.81) | 10.6 (10.6 to 10.7) | +9.0% |

The bad case goes from quadratic to linear. The cost is an extra look through the string when the text is there: 6% to 14% on the rows with a
match. "split on spaces" is slower by about 9% too. That includes the build's other changes.

## Alternatives and tradeoffs

- **Convert the whole string to bytes, as for short ones.** Simpler, and faster for many patterns (#64 is about that). It needs memory for a copy of
  every long string, also when the match is at the start.
- **Do the check on the pieces as they are converted.** It would serve ports too, but a port can't be read to the end before a match is reported.
- **A matcher without backtracking.** It would remove this kind of slowness altogether, and would be a new regexp engine.
- **Tradeoff:** patterns whose needed text is present, or that have none, can still take quadratic time or worse. So can a port.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
