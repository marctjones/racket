# 159: `regexp-replace*` misses matches after a lookbehind

Issue #159. Branch `patch/159-regexp-replace-lookbehind`. File: `racket/src/regexp/match/search.rkt`.

## Problem

```racket
(regexp-replace* #rx"(?<=bb)b*?b" "bbbbb" "-") ; "bb--b", should be "bb---"
```

`regexp-match-positions*` finds all three matches, and so does `regexp-replace*` in a string of 64 characters or more. The check for a text that every match
needs (here `bb`) looked from the search position on. `regexp-replace*` goes on in the same string after each match, and the text of a lookbehind
can come before that position.

## Patch

The check starts earlier by the length of the pattern's longest lookbehind, but not before the start of the input. For a pattern without lookbehind nothing changes.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/regexp-lookbehind-replace.rkt` | 2 of 4 fail | all pass |
| `rx.rktl` in Racket's suite, with 3 new cases | 2 fail | all pass |

Racket's own suite on the patched build, Linux x86_64: all pass but two, which fail in the same way without the patches: `old-make-zo.rkt` is outdated (#147), and `tests/net` needs a name server and a package that weren't there.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine patches of this batch. Median of 5 runs and the range (`fixes/bench-regexp-needed-text.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| needed text is missing, 63 characters, ns | 312 (306 to 315) | 302 (301 to 307) | -3.4% |
| needed text at the start of 103, ns | 645 (643 to 659) | 686 (680 to 694) | +6.2% |

The first row uses the changed code: no measurable cost. The second goes through the code of issue 63.

## Alternatives and tradeoffs

- **Leave lookbehinds out of the needed text.** Also correct, but patterns whose only fixed text is in a lookbehind lose the quick check.
- **Tradeoff:** the check can now find the text in a place where it no longer helps, and then the search runs in full. That is slower than a wrong answer and nothing worse.

## Not tested

Issue #21 (a lookbehind inside a lookbehind) makes the length too small. It has a patch of its own in another thread. macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
