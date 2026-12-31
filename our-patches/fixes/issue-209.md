# 209: a bad memory access ended Racket on 64-bit Windows

Issue #209. Patch: branch `patch/209-invalid-memory` (`racket/src/ChezScheme/c/schsig.c`). Racket CS only.

## Problem

When a program reads memory that it may not, through the foreign interface or an unsafe operation, Racket CS raises the exception "invalid memory reference". On Windows x64 the process could end instead, with code c0000005. No handler ran, and output still in Racket's buffers was lost.

Windows looks for a handler by walking up the stack, and needs a table for each function on the way. Code that Racket generates has no such table. Windows then takes its frame for a much simpler one, and finds the next only if nothing else is on the stack there. A fault in a C function that Racket calls never got through. A fault in the generated code itself did or didn't, depending on the program: Racket's release for Windows ended for all the cases in the issue, and the build measured here only for the C function.

## Patch

Racket on Windows ARM64 already uses another mechanism, a vectored handler, which Windows calls before it looks at the stack. The patch uses it on x64 too.

Such a handler also sees faults that a C function means to catch itself. So the patch first walks the C functions that were called since the last generated code, by their tables, and stays out of the way if one of them has a handler.

## Tests, before and after

`our-patches/tests/issue-209.rkt`, each case in a process of its own. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS:

| Case | Without the patch | With it |
|---|---|---|
| `ptr-ref` and `ptr-set!` of address 8, `unsafe-car` of a number | exception | exception |
| `strlen` of address 8 | ended, c0000005 | exception |
| `ptr-ref` in a callback from `qsort` | exception | exception |
| 5,000 faults with collections between them | 5,000 exceptions | 5,000 exceptions |
| `IsBadReadPtr`, which causes a fault and catches it itself | `#t` | `#t` |

Under Wine, with a build by the MinGW compiler, the first case ended the process without the patch, and all pass with it except `IsBadReadPtr`: Wine doesn't announce its own handlers in the tables.

The branch has a test in Racket's own suite, `foreign-test.rktl`.

## Performance, before and after

Medians, same machine:

| Operation | Without | With |
|---|---|---|
| Call of `strlen` | 8.4 ns | 8.2 ns |
| `ptr-ref` | 1.4 ns | 1.4 to 1.6 ns |
| Raise and catch a Racket exception | 309 ns | 310 ns |
| `IsBadReadPtr` of a bad address | 1.45 µs | 1.54 µs |

Only a fault pays, by about 0.1 µs when a C function catches it itself.

## Alternatives and tradeoffs

- **Tables for generated code.** Windows accepts them for code made at run time. This is the full answer, and would let debuggers show Racket's stack too. It needs work in the compiler for each kind of frame.
- **Taking every fault, as on ARM64.** Simpler, but breaks C libraries that catch their own.
- **What stays:** if a C function has a handler that turns the fault down, or a check for overwritten stack memory, which looks the same in the tables, the process still ends. That is no worse than before.
- After such an exception Racket's memory may be damaged, as on the other systems. The exception is for reporting and saving, not for going on as if nothing had happened.

## Not tested

A release build of Racket for Windows, which is made with the MinGW compiler. That kind of build was only tried under Wine.

Racket BC still ends for all these cases, before and after: it has no such exception on any system. The 32-bit version is unchanged, since Windows finds handlers in another way there.
