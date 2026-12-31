# 72: writing JSON strings is slow when they have characters to escape

Issue #72. Branch `patch/72-json-strings`. File: `racket/collects/json/main.rkt`.

## Problem

Each string was checked with a regexp, and every character to escape was replaced through `regexp-replace*` with a procedure. That took almost 1 µs for each newline.

## Patch

A loop looks for characters to escape, writes what is between them unchanged, and writes the escape itself.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/json-strings.rkt`: time for newlines against a simple search, and every character up to U+2FFF compared with the old way | fails: 1.13 times as long, limit 0.5 | passes |
| `tests/json` in Racket's suite, with 15 new cases | all pass: they check results, since the gain in time is too small for a safe limit | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first batch and these eleven. Median of 5 runs and the range (`fixes/bench-json-strings.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 5 letters, ns | 657 (656 to 660) | 485 (482 to 491) | -26.1% |
| 8,000 letters, ms | 0.16 (0.15 to 0.16) | 0.07 (0.07 to 0.07) | -55.7% |
| 8,000 newlines, ms | 6.54 (6.40 to 6.67) | 0.26 (0.26 to 0.26) | -96.1% |
| 100 lines of text, ms | 0.38 (0.38 to 0.39) | 0.09 (0.09 to 0.09) | -77.6% |
| 8,000 Greek letters, as \u, ms | 8.68 (8.59 to 8.76) | 1.33 (1.32 to 1.34) | -84.6% |
| 1,000 small objects, ms | 2.23 (2.17 to 2.25) | 1.41 (1.37 to 1.43) | -36.7% |

25 times faster for text with many escapes, and faster for plain text as well.

## Alternatives and tradeoffs

- **Escape in the regexp's replacement string.** It can't make `\uXXXX`.
- **Tradeoff:** about 25 more lines, and two places that know which characters to escape instead of one.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
