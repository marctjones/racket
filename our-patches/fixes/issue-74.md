# 74: converting paths to strings and back is slow on Linux

Issue #74. Branch `patch/74-locale-conversion`. Files: `racket/src/io/locale/parameter.rkt`, `string.rkt`.

## Problem

Paths are converted with the encoding of the current locale. On Linux that went through the system's converter (`iconv`) for every path, even if the encoding is UTF-8 or the path is plain ASCII. On macOS
and Windows, Racket already takes the default locale as UTF-8.

While looking at this code, I found a mistake in `bytes->string/locale`: it ignored its `start` and `end` arguments (#356).

## Patch

Racket remembers the encoding of the current locale. If that is UTF-8, or if it is ASCII and the text is plain ASCII too, it converts the text itself. Anything else, such as bytes that are not valid, still goes to the system's converter, so the
results stay the same. The function also honours `start` and `end` now.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/locale-paths.rkt`: time against UTF-8, and results in three locales | fails: 6 times as long, and 2 wrong results in each locale | passes |
| `unicode.rktl` in Racket's suite, with 21 new cases | 4 fail, all about #356 | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first batch and these eleven. Median of 5 runs and the range (`fixes/bench-locale-paths.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| path->string, default locale, ns | 868 (811 to 1205) | 303 (298 to 431) | -65.1% |
| string->path, default locale, ns | 852 (839 to 1165) | 292 (284 to 390) | -65.7% |
| build-path, 3 strings, default locale, ns | 2372 (2314 to 3316) | 626 (600 to 893) | -73.6% |
| path->string, C.UTF-8, ns | 735 (670 to 820) | 250 (232 to 348) | -65.9% |
| string->path, C.UTF-8, ns | 678 (662 to 685) | 203 (194 to 281) | -70.0% |
| build-path, 3 strings, C.UTF-8, ns | 1819 (1806 to 1836) | 446 (431 to 669) | -75.5% |
| path->string, locale #f, ns | 135 (132 to 138) | 140 (134 to 197) | +3.5% |
| string->path, locale #f, ns | 159 (155 to 160) | 171 (170 to 246) | +7.6% |
| build-path, 3 strings, locale #f, ns | 340 (332 to 359) | 362 (361 to 564) | +6.5% |

Three to four times faster in the default locale. With the locale set to `#f` there is a cost of about 5 to 20 ns, which is close to the noise.

## Alternatives and tradeoffs

- **Always treat paths as UTF-8 on Linux.** Simplest and fastest, and wrong for someone who uses another locale.
- **Tradeoff:** the names of the two encodings are in the code. Any other encoding, such as ISO-8859-1, is as slow as before.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
