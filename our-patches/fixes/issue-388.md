# 388: compiled code is larger since Racket 9.3

Issue #388. Branch `patch/388-compiled-code-size`. File: `racket/src/ChezScheme/c/compress-io.c`.

## Problem

Racket compresses compiled code with LZ4 at the level "medium". The Chez Scheme kernel asks LZ4 for that with the constant `LZ4HC_CLEVEL_MIN`, the lowest level of the better, slower method. Racket 9.3
came with LZ4 1.10 instead of 1.9.3. In 1.10 that constant is 2 instead of 3, and level 2 is a new method that is quicker and compresses less. So the same machine code became larger on disk.
For example, `racket/list` went from 62,628 to 67,266 bytes, while its uncompressed size changed by 22 bytes.

## Patch

Ask for level 3 by number.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/compiled-code-size.rkt`: machine code at the default level is closer to the size at level "high" than to "low" | fails: the default is as large as "low" | passes |
| Racket's suite has no test for the size, and the Chez Scheme test suite was not run | not run | not run |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first three batches. Median of 5 runs and the range (`fixes/bench-compiled-code-size.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 8 modules, compiled size, bytes | 1756603 (1756603 to 1756603) | 1610519 (1610519 to 1610519) | -8.3% |
| compile 8 modules, ms | 4269 (4238 to 5986) | 4596 (4163 to 5140) | +7.7% |
| read 8 compiled modules, ms | 0.99 (0.98 to 1.03) | 1.44 (0.90 to 1.50) | +45.0% |

All of `racket/collects`: 25.87 MB before and 24.59 MB after, 5% less. The times vary more than they differ here. Compression by itself takes twice as long for level 3 (2.7 ms instead of 1.4 ms for
447 kB, measured with LZ4 alone), and decompression takes the same time.

## Alternatives and tradeoffs

- **Keep level 2** and accept larger files for a slightly shorter compile time. Compression is a small part of compiling, so I prefer the smaller files.
- **A higher level.** Level 9 makes the same code only 2.4% smaller than level 3 and takes 2.6 times as long as level 3.
- **Tradeoff:** the peak memory that Rally measured is not explained by this. The heap of `racket/base` grew with 9.4 and not with 9.3, from more code.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
