# 92: reading functions return a procedure for a special value

Issue #92. Branch `patch/92-port-specials`. Files: `racket/src/io/port/bytes-input.rkt`, `string-input.rkt`.

## Problem

A port made with `make-input-port` can give a "special" value that isn't a byte, which it does by returning a procedure. Functions
that can only return bytes or characters should raise an error for it. Six of them returned the internal procedure when the special
came first: `read-bytes`, `read-bytes!`, `peek-bytes`, `peek-bytes!`, `peek-string` and `peek-string!`. For the last two it also
happened after some characters. `read-string` and the others raised the error.

```racket
(define in (make-input-port 'p (lambda (b) (lambda args 'special))
                            (lambda (b skip evt) (lambda args 'special)) void))
(read-bytes 1 in) ; #<procedure>, should be an error
```

The caller fails later, at another place, when it uses the procedure as a byte string.

The option that refuses specials, `#:special-ok?`, is on for "allow" when it is left out. These functions passed `#f` when they went on
reading, and left it out for the first read.

## Patch

Three calls now pass the option: two with `#f`, and the one in `string-input.rkt` with what its caller asked for.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/port-specials.rkt` (22 checks) | 8 fail | all pass |
| `port.rktl` in Racket's suite, with 8 new cases | 6 cases fail, two errors each | all pass |

Racket's `portlib`, `string`, `read`, `print`, `file`, `contmark`, `thread` and `basic` tests pass with the patch, on a build with internal checks.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. This build also has the fix for 119. Nanoseconds per call,
median of 9 runs and the range (`fixes/bench-ports.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| peek-bytes, 16 bytes | 42.2 (37.8 to 57.4) | 41.4 (40.0 to 67.0) | -2.0% |
| peek-bytes!, 16 bytes | 35.0 (31.4 to 47.8) | 33.7 (31.5 to 56.1) | -3.8% |
| read-bytes, 16 bytes | 40.9 (34.0 to 51.5) | 39.8 (34.6 to 57.3) | -2.8% |
| read-bytes!, 16 bytes | 34.0 (27.3 to 40.0) | 34.2 (30.3 to 49.9) | +0.4% |
| peek-bytes, 64 KB | 6526 (5740 to 7155) | 6240 (5601 to 7382) | -4.4% |
| peek-string, 16 characters (25 runs) | 133 (115 to 214) | 135 (115 to 239) | +1.0% |
| read-string, 16 characters (25 runs) | 129 (115 to 220) | 132 (115 to 237) | +2.7% |

No measurable cost. The unpatched build compared with itself differs by up to 3.8% in the last two rows. In the first set of 9 runs
`read-string` came out 12.8% slower; that did not repeat with 25 runs.

## Alternatives and tradeoffs

- **Make "refuse" the default of `#:special-ok?`.** Safer for later callers, but `read-bytes-avail!` and its relatives, which are
  documented to return the procedure, would each have to ask for it. More changed lines to carry to each new Racket.
- **Check the result in each function.** Costs a test per call and repeats what the option does.
- **Tradeoff:** a program that relied on getting the procedure from these six functions now gets an error. The documentation never promised it.

## Not tested

macOS, Windows and Racket BC. BC has its own code for ports, which was not looked at.
