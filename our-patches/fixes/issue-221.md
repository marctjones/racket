# 221: a busy COM server ended Racket instead of being asked again

Issue #221. Patch: branch `patch/221-com-busy-server` (`racket/collects/ffi/unsafe/private/win32.rkt`).

## Problem

A COM server such as Excel can answer "busy", for example while someone types in it. `ffi/com` means to wait half a second and ask again, up to ten times. It waited with `sleep`. But it makes nearly all calls in atomic mode, where Racket can't switch to another thread, and `sleep` is an internal error there. So the first "busy" ended the call with `internal-error: attempt to deschedule the current thread in atomic mode`.

## Patch

In atomic mode, wait with Windows' own `Sleep`.

## Tests, before and after

`our-patches/tests/issue-221.rkt`. A function that answers "busy" twice stands in for the server. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS:

| Case | Without the patch | With it |
|---|---|---|
| Call outside atomic mode | third try succeeds | the same |
| Call in atomic mode | internal error | third try succeeds |
| A server that stays busy | internal error | an exception after 10 more tries |

Racket BC allows `sleep` in atomic mode. There all three cases work without the patch and with it.

The branch has a test in Racket's own suite, `com-busy.rkt`.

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

- **Leaving atomic mode to wait.** Other Racket threads could go on. But the call is in the middle of its work, with arguments that are already made for COM, and nothing there is prepared for that.
- **The cost of this patch:** all of Racket stands still while it waits, up to 5 seconds with the default settings. `current-hfun-retry-count` and `current-hfun-retry-delay` change that.

## Not tested

A real busy server, such as Excel.
