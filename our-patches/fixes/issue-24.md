# 24: date->julian/scaliger is wrong before 1900 and after 2099

Issue #24. Branch `patch/24-julian-day`. Files: `pkgs/racket-doc/scribblings/reference/time.scrbl`, `racket/collects/racket/date.rkt`.

## Problem

`date->julian/scaliger` numbers the days. It is also what the `'julian` format of `date->string` uses. Every fourth year was taken as a leap year, and a small table corrected for the years that are not, such as 1900. The table was right only from 1900 to 2099. January 1, 1800 was 2 days off, and March 1, 2100 was 1 day off. The comments in the code say that it works until 2099, but not that it fails before 1900.

## Patch

The leap days are counted by the rule of the Gregorian calendar, so all years are right. The manual said "up to 2099 BCE Gregorian", which is corrected.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-24.rkt` | 10 of 14 checks fail | all 14 pass |
| `racket/date.rktl` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 13 fixes of the sixth batch. Median of 7 runs and the range (`fixes/bench-issue-24.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| date->julian/scaliger, ns | 47.5 (46.9 to 48.9) | 79.6 (77.4 to 80.2) | +67.8% |

The call takes 32 ns longer, because there are three divisions where there was a table.

## Alternatives and tradeoffs

- **Fix the table for more centuries.** Faster by some nanoseconds, and wrong again at its end.
- **Use the Julian calendar for dates before 1582**, as historians do. The date structure is documented as Gregorian, and `find-seconds` uses that calendar for all years, so this would disagree with the rest.
- **Tradeoff:** results change for dates before 1900 and after 2099. They were wrong.

## Not tested

macOS, Windows, and Racket BC.
