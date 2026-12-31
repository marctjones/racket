# 416: `string-normalize-nfc` and its relatives take plain text apart

Issue #416. Branch `patch/416-normalize-plain-text`. File: `racket/src/ChezScheme/s/5_4.ss`.

## Problem

The four functions took every string apart into a list of characters and put it together again, also when nothing in it can change.

## Patch

They first look at the characters. If all are below a limit, the result is a copy of the string. The limits come from the Unicode tables: nothing below U+00C0 changes under NFD, below U+00A0 under NFKD and NFKC, and below U+0300
under NFC.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/normalize-plain-text.rkt`: plain text takes less than 4 times as long as a loop over it; every character below U+0400 gives the same result as through the old way | fails: 8 to 25 times as long | passes |
| New cases in `string.rktl` in Racket's suite | all pass: these check results, not speed | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first three batches. Median of 5 runs and the range (`fixes/bench-normalize-plain-text.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| nfc, 12 ASCII characters, ns | 297 (291 to 312) | 27.5 (26.8 to 36.9) | -90.7% |
| nfc, 100,000 ASCII characters, ms | 3.71 (3.60 to 3.86) | 0.12 (0.12 to 0.18) | -96.7% |
| nfc, 100,000 times é, ms | 9.44 (9.39 to 9.94) | 0.11 (0.10 to 0.17) | -98.9% |
| nfc, 100,000 ASCII characters and é, ms | 3.80 (3.78 to 3.87) | 0.11 (0.11 to 0.17) | -97.2% |
| nfd, 12 ASCII characters, ns | 120 (114 to 122) | 29.6 (28.6 to 36.2) | -75.3% |
| nfd, 100,000 ASCII characters, ms | 1.51 (1.47 to 1.74) | 0.12 (0.11 to 0.19) | -92.1% |
| nfd, 100,000 times é, ms | 5.28 (5.17 to 5.70) | 5.24 (5.09 to 8.78) | -0.7% |
| nfd, 100,000 ASCII characters and é, ms | 1.68 (1.63 to 1.91) | 1.65 (1.57 to 2.71) | -1.6% |
| nfkc, 12 ASCII characters, ns | 292 (290 to 301) | 25.9 (23.9 to 33.9) | -91.1% |
| nfkc, 100,000 ASCII characters, ms | 3.70 (3.67 to 3.73) | 0.13 (0.12 to 0.20) | -96.5% |
| nfkc, 100,000 times é, ms | 9.62 (9.30 to 9.78) | 9.51 (9.36 to 16.9) | -1.2% |
| nfkc, 100,000 ASCII characters and é, ms | 3.87 (3.83 to 3.88) | 3.87 (3.73 to 6.66) | -0.0% |
| nfkd, 12 ASCII characters, ns | 117 (116 to 119) | 27.3 (26.7 to 36.7) | -76.7% |
| nfkd, 100,000 ASCII characters, ms | 1.49 (1.45 to 1.55) | 0.13 (0.12 to 0.21) | -91.5% |
| nfkd, 100,000 times é, ms | 5.33 (5.03 to 5.57) | 5.37 (5.23 to 9.04) | +0.8% |
| nfkd, 100,000 ASCII characters and é, ms | 1.67 (1.61 to 1.68) | 1.69 (1.64 to 2.93) | +0.9% |



## Alternatives and tradeoffs

- **Use the "quick check" property of Unicode** for every character. More text would profit, but it needs another table.
- **Tradeoff:** text with one late character that does change is looked at twice. The extra time was too small to measure.

## Not tested

The Chez Scheme test suite. macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
