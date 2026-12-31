# 125: a procedure generated for `any/c` prints when it is called

Issue #125, only the point about left-over debugging output. The other points of that issue are still open.
Branch `patch/125-stray-print`. File: `racket/collects/racket/contract/private/misc.rkt`.

## Problem

`contract-random-generate` makes up a value that satisfies a contract. For `any/c` that value is sometimes a procedure. When such a
procedure is called, it prints a line such as `3 values` to the current output port. Whoever tests a program this way finds the lines mixed into
the program's own output.

```racket
(for/list ([i (in-range (let ([ans (rand-nat)])
                          (printf "~s values\n" ans)
                          ans))])
  (random-any/c env fuel))
```

The `let` picks how many results the procedure returns, and the `printf` shows that number: a debugging aid that stayed in.

## Patch

`(in-range (rand-nat))`. The `let` was there only so that the number could be printed and then returned, so it goes too.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-125.rkt` | 1 of 2 checks fails | both pass |
| `random-generate.rkt` in Racket's contract tests, with a new case | the new case fails | all pass |

All 76 files of Racket's contract tests give the same result with and without the four patches 25, 122, 124 and 125 together. Three files report failures in both, and `all.rkt` was stopped after 60 s in both.

## Performance, before and after

Linux x86_64, 4 shared cores, the official 9.4 build with and without this patch. Median of 7 runs and the range (`fixes/bench-issue-125.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| call a generated procedure, ns | 6856 (6657 to 7328) | 5679 (5387 to 8418) | -17.2% |

The printing is what is saved. The output went nowhere in this measurement; on a terminal it costs more.

## Alternatives and tradeoffs

- **Delete only the `printf` line.** A smaller change, but it leaves `(let ([ans (rand-nat)]) ans)`, which does nothing.
- **No test.** Reasonable for a stray print. The test is 14 lines and could be left out if a reviewer finds it too much.
- **Tradeoff:** none found. The number of random choices is the same, so a fixed seed still gives the same values.

## Not tested

macOS, Windows, Racket BC, a full `raco setup`, and Racket's current development source. The patch was put on the official Racket 9.4 build
for Linux x86_64; Racket was not built from source.
