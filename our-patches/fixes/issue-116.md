# 116: the build with internal checks stops

Issue #116. Branch `patch/116-code-flags`. File: `racket/src/ChezScheme/s/compile.ss`.

## Problem

`racket/src/configure --enable-check` makes a Racket that checks its own internals, which is the best way to test a change to the
runtime. The build of 9.4 stops while it compiles `ffi/unsafe`, with a message that has nothing to do with the cause:

```
not-in-system-wind: call-in-empty-metacontinuation-frame: assertion failed
```

The error behind it is `put-u8: 256 is not an octet`. The compiler writes the flags of each function as one byte, and
`code-flag-no-interrupt-trap`, which came with `__disable_interrupts` in February 2026, is the ninth bit. A normal build doesn't check
the value and drops that bit.

## Patch

`(put-u8 p (fxlogand subtype #xFF))`: the byte is cut to eight bits on purpose. The only use of the flag that was found is inside the
compiler, before the function is written, so nothing is lost.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| The whole build with `--enable-check` | stops with the message above | completes |
| `our-patches/tests/chez-code-flags.ss`, build with checks | fails: 256 is not an octet | passes |
| The same, normal build | passes | passes |

A normal build can't show the fault. The branch also has a case in Chez Scheme's own `mats/foreign.ms`; its code was run by itself on the
patched build with checks and passes, the rest of that suite was not run here.

## Performance, before and after

Linux x86_64, 4 shared cores, two normal builds. Median of 9 runs and the range (`fixes/bench-compile.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| Expand and compile `racket/list`, ms | 164 (156 to 168) | 166 (162 to 254) | +1.1% |
| Size of the compiled code, bytes | 69115 | 69115 | 0 |

No measurable cost, and the compiled code of that module is the same to the last byte in both builds. Programs that are already compiled aren't affected.

## Alternatives and tradeoffs

- **Write the flags as a number of any length** (`put-uptr`). It keeps the ninth bit, but changes the format of compiled files: the C code that
  loads them must change too, and every compiled file and boot file has to be made again.
- **Move the flag to a free bit among the first eight.** All eight are taken.
- **Clear the flag earlier in the compiler.** Cleaner in principle, but it spreads over several places.
- **Tradeoff:** a tenth flag added later would be dropped silently as well. The comment at that line says so.

## Not tested

macOS, Windows, processors other than x86_64, and the misleading message, which is a fault of its own.
