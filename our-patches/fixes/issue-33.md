# 33: read-json raises the wrong exceptions for some bad input

Issue #33. Branch `patch/33-json-bad-input`. Files: `racket/collects/json/main.rkt`.

## Problem

Bad JSON should raise `exn:fail:read`, so that a program can handle it. Some input raised internal errors:

| Input | Error |
|---|---|
| `tr` | `bytes: contract violation` |
| `0.05e` | `substring: contract violation` |
| `"\u12` | a plain error, not `exn:fail:read` |
| `x~a` | `format: format string requires 1 arguments, given 0` |

The last one is new, found while writing the patch: the message was used as a format string, so any `~` in the bad part of the input could cause it.

## Patch

- The end of the input inside `true`, `false`, `null` or a `\u` escape is reported as such.
- The number in the message gets its leading zeros and its sign.
- The input is no longer part of a format string.
- There is a space in "unexpected end-of-file after".

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-33.rkt` | 15 of 19 checks fail | all 19 pass |
| `json/json.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 13 fixes of the sixth batch. Median of 7 runs and the range (`fixes/bench-issue-33.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 200 objects, us | 790 (777 to 807) | 795 (789 to 856) | +0.6% |
| [true, false, null], ns | 1,436 (1,386 to 1,527) | 1,498 (1,408 to 1,567) | +4.3% |
| bad input: 1.x, us | 12.9 (12.5 to 13) | 12 (11.7 to 12.3) | -6.8% |

Good input takes the same time within the range of the runs.

## Alternatives and tradeoffs

- **Catch every error at the top and raise `exn:fail:read`.** Shorter, but it hides real faults, and the message would say nothing useful.
- **Tradeoff:** the text of some messages changes. The exception is still `exn:fail:read` and not `exn:fail:read:eof` when the input ends too early, as before.

## Not tested

macOS, Windows, and Racket BC.
