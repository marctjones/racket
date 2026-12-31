# 102: #:alignment gives structs the wrong size

Issue #102. Branch `patch/102-cstruct-alignment`. Files: `racket/src/cs/rumble/foreign.ss`.

## Problem

`define-cstruct` and `make-cstruct-type` take an alignment, which works like `#pragma pack` in C: no member is aligned to more than that. The offsets of members were right, but the size of the
whole struct was often wrong.

| Members | Alignment | Size in Racket | Size in C |
|---|---|---|---|
| int8, int8, int8, int16 | 4 | 4 | 6 |
| int8, int8, int8, int16 | 16 | 2 | 6 |
| int32, int16, int8, int64 | 4 | 20 | 16 |
| int8, int64 | 2 | 16 | 10 |

When the size is too small, making a struct writes past its memory. The padding was tested with one alignment and computed with another. Such a struct was also passed to C functions with the natural layout.

## Patch

Each member uses the smaller of its own alignment and the given one, and the whole struct the largest of these. For calls by value, the struct is declared to Chez Scheme as packed, with the padding spelled out.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-102.rkt` | 7 of 7 checks fail, then it stops with an error | all 8 pass |
| `foreign-test.rktl` in Racket's suite, 6 layouts and a call by value | fail | pass |
| 300 random structs compared with the C compiler: size, alignment, passed and returned by value (part of the test in this folder) | many differ, then a crash | all agree |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-102.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| make-cstruct-type, 4 fields, ns | 124 (121 to 145) | 130 (121 to 134) | +4.6% |
| make-cstruct-type, 4 fields, #:alignment 4, ns | 130 (120 to 144) | 146 (137 to 153) | +13.0% |
| make a struct, ns | 53.7 (51.9 to 56.2) | 51.5 (49.1 to 54.5) | -4.0% |
| read a field, ns | 17.4 (17.0 to 17.6) | 17.5 (17.3 to 17.9) | +0.8% |
| call that returns a struct, ns | 207 (187 to 244) | 191 (186 to 214) | -7.3% |
| make a C function type with a struct, us | 39.8 (37.7 to 68.5) | 40.6 (38.2 to 57.2) | +2.2% |

Making a type with an alignment comes out 13% slower (16 ns, once per type). Using structs shows no measurable difference.

## Alternatives and tradeoffs

- **Correct the size only.** Smaller, and it removes the memory fault. Calls by value would still have the wrong layout.
- **Refuse such structs by value.** Safe, but C libraries do it.
- **Tradeoff:** the size of some existing structs changes. Where a program made up for the wrong size by hand, that has to go.
- The documentation says that the alignment "is used for all" members. "At most" would be right; the patch leaves the text alone.

## Not tested

macOS, Windows, and Racket BC. Only x86_64. Rules for passing packed structs in registers differ on ARM, and that is the part to look at there.
