# 137: output that isn't UTF-8 went wrong in a Windows console

Issue #137. Patch: branch `patch/137-console-bytes` (`racket/src/rktio/rktio_fd.c`).

## Problem

Racket converts what it writes to a console from UTF-8 to Windows' 16-bit characters, and counts first how many there will be. For bytes that aren't UTF-8, Windows can make more characters than Racket counted. Then:

- **Windows refused**, and Racket wrote its replacement character over the first two bytes of the program's own byte string, and an undefined character to the console.
- **Bytes were lost.** Racket wrote at most 1,024 characters at a time, but reported more bytes as written than it had converted.

A third slip nearby: when Windows has too little memory for a write, the code that keeps CR and LF together compared one byte with both.

## Patch

Make room for one character for each byte, which is always enough. Report the bytes that were really converted. Compare the two bytes next to each other.

## Tests, before and after

`our-patches/tests/issue-137.rkt` writes to a real console and reads the screen. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS and BC:

| Case | Without the patch | With it |
|---|---|---|
| Bytes `C0 80 61 62 63` on the screen | `�bc` | `��abc` |
| The byte string `C0 80` after writing it | `FD FF` | unchanged |
| 1,500 bytes `FF` in one write, reported as written | 1,500, of which 476 were lost | 1,024, and the rest with the next write |
| Valid UTF-8 | right | right |

The branch has a test in Racket's own suite, `port.rktl`.

## Performance, before and after

Not measured. The buffer for a write is larger, at most 8 KB instead of 2 KB, and lives for one call.

## Alternatives and tradeoffs

- **Asking Windows first how many characters there will be.** A second conversion for every write.
- **UTF-8 as the console's own encoding.** Changes the console for other programs, and older versions of Windows have faults there.

## Not tested

A console with too little memory for a write, which is when the third slip matters.
