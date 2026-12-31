# 222: a vector couldn't be passed for an array of undeclared size

Issue #222. Patch: branch `patch/222-com-vector-argument` (`racket/collects/ffi/unsafe/com.rkt`).

## Problem

The type of a COM array whose size isn't declared is written `(array ? T)`. Passing a vector for one failed with "unsupported type ?", because the code took the `?` for the type of the elements.

## Patch

Take the element type, and the size from the vector. With more than one dimension the sizes come from the first vector at each level.

## Tests, before and after

`our-patches/tests/issue-222.rkt` passes vectors to an object and reads them back. A `Scripting.Dictionary`, which comes with Windows, stands for the server. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS and BC with the same results:

| Type | Without the patch | With it |
|---|---|---|
| `(array 3 int)`, `(array 2 (array 3 int))`, and no type | right | right |
| `(array ? int)`, `(array ? string)`, `(array ? any)` | error | right |
| `(array ? (array ? int))`, `(array 2 (array ? int))` | error | right |

The branch has a test in Racket's own suite, `com-array.rkt`.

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

- **Checking that all inner vectors have the same length.** Not done. A longer one than the first is an error from COM, as before for declared sizes, and a shorter one leaves zeros.

## Not tested

A method whose own description asks for such an array. The test gives the type in the call.
