# 105: format reports the wrong argument

Issue #105. Branch `patch/105-format-first-error`. Files: `racket/src/cs/schemified/io.scm`, `racket/src/io/format/printf.rkt`.

## Problem

When two arguments of `format` have the wrong type, the error for the second replaced the first one, and then the code that turns a number into text failed on the first argument:

```racket
(format "~x ~c" "no" 'nc)
; number->string: contract violation, given: "no"
```

The list of arguments in the message also left out those before the wrong one.

## Patch

The first error is kept, and the message lists all arguments. It is now "format string requires a exact integer, given something else; bad argument: "no"".

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-105.rkt` | 3 of 8 checks fail | all 8 pass |
| `racket/file.rktl` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 13 fixes of the sixth batch. Median of 7 runs and the range (`fixes/bench-issue-105.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| ~a, ns | 42.3 (41.4 to 43) | 44.1 (41.6 to 80) | +4.2% |
| ~x, ns | 522 (508 to 564) | 521 (508 to 923) | -0.1% |
| ~x ~c ~a, ns | 940 (932 to 989) | 946 (930 to 969) | +0.7% |
| a wrong argument, ns | 5,505 (5,440 to 5,717) | 5,723 (5,622 to 5,924) | +4.0% |

No measurable change for a correct call. Raising the error takes the same time within the range of the runs or slightly more, because all arguments are printed.

## Alternatives and tradeoffs

- **Stop at the first error.** The check first goes through the whole format string, because a wrong number of arguments is reported first. The patch keeps that.
- **Tradeoff:** none found. The grammar slip "a exact integer" is left as it is.

## Not tested

macOS, Windows, and Racket BC.
