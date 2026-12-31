# 30: gunzip and inflate make up data when the input is cut off

Issue #30. Branch `patch/30-gunzip-cut-off`. Files: `racket/collects/file/gunzip.rkt`.

## Problem

When compressed data ended early, `inflate` and `gunzip-through-ports` often returned normally, with some bytes made up. A download that was cut off then looks complete.

Decoding looks ahead by some bits. At the end of the input the decoder fills in bytes of 255, which is needed, because the last symbol can be shorter than the bits it looks at. Nothing checked
whether those bits were used.

## Patch

The decoder counts the bits that it filled in. Once the input has ended, it checks after each symbol that they are all still unused. If not, it raises "inflate: unexpected EOF". The old code also stopped the
decoding loop at the first look past the end, which lost the last symbols when nothing followed the data; that condition is gone.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-30.rkt` | 2 of 6 checks fail | all 6 pass |
| `gzip.rkt` in Racket's suite (`racket-test/tests/file`), every cut of a short text | 15 fail | pass |
| 1,200 random cuts of random data | 676 accepted | none accepted |
| 400 random streams made by zlib | decoded correctly | decoded correctly |
| Racket's `unzip`, `unpackers`, `packers` and `zip-round-trip` tests | pass | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-30.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| gunzip, 1 MB of text, ms | 16.5 (16.3 to 17.9) | 16.3 (15.6 to 17.0) | -1.4% |
| gunzip, 1 MB of random bytes, ms | 16.1 (15.6 to 16.5) | 17.2 (16.7 to 17.7) | +7.1% |
| gunzip, 24 bytes, us | 43.9 (42.5 to 46.1) | 43.4 (42.5 to 45.0) | -1.0% |

Text shows no difference. Random bytes, which hardly compress, come out 7% slower (1.1 ns per byte), with ranges that don't overlap. That path runs one more test for each byte.

## Alternatives and tradeoffs

- **Check the CRC and length** that follow gzip data. It would find other damage too. Racket reads them and does not compare them, before and after this patch. It costs time for each byte, and `inflate` alone has no CRC. Worth a separate patch.
- **Check once at the end.** Cheaper, but made-up output is then written before the error.
- **Tradeoff:** programs that relied on reading part of a damaged file get an error at the end. The output up to there is written as before.

## Not tested

macOS, Windows, and Racket BC.
