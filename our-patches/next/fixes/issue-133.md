# 133: `date-dst?` was always `#f` on Windows

Issue #133. Patch: branch `patch/133-date-dst` (`racket/src/rktio/rktio_time.c`).

## Problem

`(date-dst? (seconds->date s))` was `#f` all year on Windows, although the offset and the name of the time zone were right for daylight saving time. The code found out which half of the year it was, used that for the offset and the name, and forgot the flag.

## Patch

One line sets the flag.

## Tests, before and after

`our-patches/tests/issue-133.rkt`, offset in seconds and flag for January and July 2025. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS and BC:

| Time zone | Without the patch | With it |
|---|---|---|
| Pacific | -28800 `#f`, -25200 `#f` | -28800 `#f`, -25200 `#t` |
| Sydney | 39600 `#f`, 36000 `#f` | 39600 `#t`, 36000 `#f` |
| UTC | 0 `#f`, 0 `#f` | 0 `#f`, 0 `#f` |

The script changes the machine's time zone, so it does that only on GitHub's machines. Elsewhere it uses the one that is set. The branch has a test in Racket's own suite, `date.rktl`.

## Performance, before and after

`seconds->date`, median: 1.57 µs without the patch, 1.58 µs with it.

## Alternatives and tradeoffs

None worth naming. A program that worked around the fault by comparing offsets still works.

## Not tested

Time zones whose winter time is the exception, such as Ireland's in some databases. Windows treats Irish summer time as daylight saving time.
