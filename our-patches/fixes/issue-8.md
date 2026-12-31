# 8: long strings that differ in the middle get the same hash code

Issue #8. Branch `patch/8-string-hash`. File: `racket/src/ChezScheme/s/newhash.ss`.

## Problem

For a string of more than 16 characters, `string-hash` looked at the first five, the last five and about 16 in between. Byte strings and paths went the same way. Keys that
differ only elsewhere, such as numbered files in a long path, had the same code. 20,000 paths took a second to put into a table, and
8000 strings of 404 characters took six. Someone who can choose the keys can use that.

## Patch

Every character and every byte counts.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/hash-long-string.rkt` | fails: 26 codes for 40 strings that differ in one place | passes |
| `hash.rktl` in Racket's suite, with 18 new cases | 9 fail | all pass |

Racket's own suite on the patched build, Linux x86_64: all pass but two, which fail in the same way without the patches: `old-make-zo.rkt` is outdated (#147), and `tests/net` needs a name server and a package that weren't there.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine patches of this batch. Median of 5 runs and the range (`fixes/bench-hash-long-string.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 8000 strings of 404 into a table, ms | 6142 (6125 to 6225) | 15.2 (14.6 to 15.8) | -99.8% |
| 8000 byte strings of 404 into a table, ms | 1164 (1154 to 1364) | 22.9 (22.5 to 23.8) | -98.0% |
| 20,000 paths of 70 into a table, ms | 985 (935 to 1177) | 15.2 (14.6 to 17.9) | -98.5% |
| hash code, string of 8, ns | 13.4 (13.1 to 13.8) | 13.2 (12.6 to 13.4) | -1.8% |
| hash code, string of 16, ns | 25.3 (24.6 to 25.9) | 25.7 (22.4 to 26.5) | +1.7% |
| hash code, string of 32, ns | 38.3 (36.5 to 41.0) | 45.4 (44.9 to 49.5) | +18.5% |
| hash code, string of 100, ns | 41.1 (39.2 to 43.8) | 158 (157 to 158) | +284.4% |
| hash code, string of 1000, ns | 43.1 (42.0 to 48.9) | 1631 (1628 to 1639) | +3682.5% |
| hash code, string of 100000, ns | 106 (93.2 to 118) | 164250 (163870 to 165304) | +155575.6% |
| hash code, byte string of 1000, ns | 48.5 (45.8 to 53.7) | 1640 (1633 to 1778) | +3278.9% |
| look up a string of 25 among 1000, ns | 113 (113 to 114) | 99.2 (98.6 to 99.5) | -12.3% |

Tables with such keys are 50 to 400 times faster. Hashing itself is no longer constant for long strings: 1.6 ns for each character, against
1 ns to compare two equal strings, which every successful lookup does anyway. A string of 25 is looked up slightly faster than before. Compiling `racket/list` takes the same time (125 ms).

## Alternatives and tradeoffs

- **A larger sample**, such as 256 positions. It limits the cost for very long strings, and leaves the fault for keys that differ between the positions.
- **Every character up to some length, a sample beyond it.** The same, for longer strings only. This is the one to choose if a program uses strings of 100,000 characters as keys
  and rarely finds them: each lookup now takes 0.16 ms.
- **A secret starting value for each run.** Only that stops someone who computes collisions on purpose. Codes would then differ from run to run, and so
  would the order of tables.
- **Tradeoff:** the cost above, and codes that differ from those of plain 9.4.

## Not tested

Chez Scheme's own tests (`mats/hash.ms`). macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
