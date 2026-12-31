# 223: setting a COM property with an index failed

Issue #223. Patch: branch `patch/223-com-indexed-property` (`racket/collects/ffi/unsafe/com.rkt`).

## Problem

`(com-set-property! obj (list "Item" 3) "value")` passes the index and the value. COM wants to be told that one of them, the value, has a name. Racket said that both do, and gave only one name. The server read the other one from the memory behind it, and usually refused the call: "Invalid number of parameters".

## Patch

Say that one argument has a name, however many indexes there are.

## Tests, before and after

`our-patches/tests/issue-223.rkt`. A `Scripting.Dictionary`, which comes with Windows, stands for the server. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS:

| Case | Without the patch | With it |
|---|---|---|
| Set an item that exists, 100 times | error 8002000e | right |
| Set a new item | error 8002000e | right |
| Rename a key | error 8002000e | right |
| Set a property without an index | right | right |

The branch has a test in Racket's own suite, `com-index.rkt`. It can pass by luck without the patch, because it depends on what lies in memory behind the name. Under Wine it did, and with Racket BC on Windows all cases of the script were right without the patch, too.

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

None. This is what COM's rules ask for.

## Not tested

Excel, where the issue's example comes from. Racket's old test for Excel sets a cell with an index, so some servers may have accepted the wrong call.
