# 224: a date with a fraction of a second couldn't be passed to COM

Issue #224. Patch: branch `patch/224-com-date-fraction` (`racket/collects/ffi/unsafe/com.rkt`).

## Problem

Racket counts the fraction of a second in nanoseconds, Windows in milliseconds. The code multiplied by 1,000 where it had to divide by 1,000,000, so nearly every such date didn't fit: `given value does not fit primitive C type`. `(current-date)` gives a date with a fraction, so passing the current time failed. The way back had a wrong factor too.

## Patch

The right factor in both directions.

## Tests, before and after

`our-patches/tests/issue-224.rkt` passes dates to an object and reads them back. A `Scripting.Dictionary`, which comes with Windows, stands for the server. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS and BC with the same results:

| Date | Without the patch | With it |
|---|---|---|
| no fraction | right | right |
| 1,000 ns to 999,999,999 ns | error | right to the second |
| `(current-date)` | error | right |

The branch has a test in Racket's own suite, `com-date.rkt`.

## Performance, before and after

Medians, Racket CS, with the patches for 221 to 224 together:

| Operation | Without | With |
|---|---|---|
| Get a property | 2.8 µs | 2.7 µs |
| Set a property | 6.4 µs | 6.2 µs |
| Pass a number | 8.8 µs | 8.6 µs |
| Pass a date | 9.6 µs | 9.6 µs |
| Pass a vector of 100 numbers | 78 µs | 81 µs |

No difference that is larger than the spread between runs.

## Alternatives and tradeoffs

- **Keeping the fraction.** Windows' own conversion between the two kinds of date drops it: the dates came back without it. A COM date could hold it, but Racket would have to do the arithmetic itself.

## Not tested

Whether any version of Windows gives a fraction back.
