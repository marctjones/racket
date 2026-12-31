# 414: `~a` spends nearly all of its time on a contract

Issue #414. Branch `patch/414-tilde-a`. File: `racket/collects/racket/format.rkt`.

## Problem

`~a`, `~s`, `~v`, `~e`, `~.a`, `~.s` and `~.v` are exported with a contract for their ten keywords. It is checked on every call. A call without keywords can't break it, because it accepts any values.

## Patch

The exported names are now macros. A call without a keyword goes to a plain function. A call with a keyword, and any other use of the name, such as `(map ~a l)` or `(apply ~a l)`, goes to the function with the
contract as before. Error messages still name the caller's module.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/tilde-a.rkt`: `(~a string)` takes less than 3 times as long as `(format "~a" string)`; results, error messages and names are the same in all forms | fails: 13 times as long | passes |
| New cases in `format.rkt` in Racket's suite | all pass: these check results, not speed | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first three batches. Median of 5 runs and the range (`fixes/bench-tilde-a.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| (~a string), ns | 398 (394 to 401) | 2.27 (2.18 to 2.30) | -99.4% |
| (~a 12), ns | 444 (443 to 449) | 39.7 (39.1 to 43.0) | -91.0% |
| (~a string 'd 12), ns | 595 (588 to 597) | 133 (131 to 139) | -77.7% |
| (~s string), ns | 973 (963 to 1631) | 438 (431 to 442) | -55.0% |
| (~a string #:width 10), ns | 570 (563 to 1016) | 567 (558 to 695) | -0.5% |
| (map ~a list of 3), ns | 1363 (1350 to 1968) | 1353 (1345 to 1379) | -0.7% |
| (format ~a 12), ns | 34.9 (34.3 to 35.2) | 35.6 (35.1 to 37.0) | +2.0% |



## Alternatives and tradeoffs

- **Check the arguments by hand in the functions.** That would speed up calls with keywords too, but changes the error messages.
- **Tradeoff:** the message says that the contract is defined at the line of the macro instead of the line of the export list.
- **Tradeoff:** a program that inspects expanded code sees another name than before for a call without keywords.

## Not tested

Typed Racket, which has its own table of types for library functions, was not tried with this change. It is a separate package. macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
