# 106: hash-copy of a contracted hasheqv table loses keys

Issue #106. Branch `patch/106-hash-copy-eqv`. Files: `racket/src/cs/rumble/hash.ss`.

## Problem

`hash-copy` of a mutable `hasheqv` table with a contract or chaperone made a table that compares keys with `eq?`. Flonums and large integers were then not found in the copy.

## Patch

The three cases for strong, weak and ephemeron tables make a table that uses `eqv?`.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-106.rkt` | 6 of 12 checks fail | all 12 pass |
| `chaperone.rktl` in Racket's suite, new cases | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-106.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| copy a chaperoned hasheqv of 1,000 fixnums, us | 180 (178 to 241) | 179 (178 to 183) | -0.2% |
| copy a chaperoned weak hasheqv of 1,000 fixnums, us | 187 (187 to 190) | 187 (185 to 190) | -0.2% |
| copy a chaperoned hasheq of 1,000 fixnums, us | 173 (170 to 176) | 166 (164 to 330) | -4.2% |
| copy a chaperoned hasheqv of 1,000 flonums, us | 195 (192 to 200) | 212 (211 to 217) | +8.3% |

Copying a table of flonums takes 8% longer, because comparing with `eqv?` is more work for them. Tables of small integers and `hasheq` tables do not change.

## Alternatives and tradeoffs

- **Copy the plain table inside** and skip the chaperone. Faster, but a chaperone may change keys and values, and the copy has to show that.
- **Tradeoff:** the time above.

## Not tested

macOS, Windows, and Racket BC.
