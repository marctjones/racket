# 91: one refused certificate makes every HTTPS connection fail, and a valid one can be refused

Issue #91. Branch `patch/91-refused-certificates`: `racket/collects/openssl/private/add-cert.rkt`.

## Problem

On Windows and macOS, Racket reads the system's trusted certificates and hands each to OpenSSL's function `d2i_X509`. That had two faults:

1. **A refusal stopped everything.** OpenSSL returns a null pointer for a certificate that it can't read. Racket's declaration of the function said that this never happens, so it raised an error, and no checked HTTPS connection could be made at all. Installing packages failed too.
2. **A valid certificate could be refused.** `d2i_X509` takes the address of a variable that holds the address of the bytes. A garbage collection updates addresses that Racket knows, but not that inner one. If one came just before the call, and other data had taken the old place, OpenSSL read the wrong bytes.

This stopped the fork's own Windows checks with `X509*->C: argument is not non-null X509*' pointer`. Which of the two caused it is unknown, but the second also hit a valid certificate on Windows with the released 9.4.

## Patch

- A refused certificate gives `#f`. The code that loads the system's certificates by default already skips `#f`. If a program asks for one certificate store by name, it gets an error that names the store.
- OpenSSL's queue of errors is emptied after a refusal, so that a later step doesn't report an old error as its own.
- The bytes are copied to memory that the garbage collector doesn't move.

## Tests, before and after

`pkgs/racket-test/tests/openssl/bad-cert.rkt` tests both faults. `issue-91.rkt` does the same and measures.

| | Without the patch | With the patch |
|---|---|---|
| Refused certificate, Linux and Windows | error | `#f`, and no error is left |
| Valid certificate for 10 s while garbage is collected, Linux | refused 3 to 9 times in about 200,000 tries, in each of 5 runs | never, in 3 runs |
| The same, Windows (1 run, with an ordinary certificate) | refused 10 of 177,026 times | refused 0 of 195,127 times |
| The part of `bad-cert.rkt` for a valid certificate, Linux | fails in 8 of 8 runs | passes |

A garbage collection has to come at one short moment, so the test needs many tries. It uses a certificate with a key of an unknown kind, which OpenSSL reads four times as fast. By the numbers above, it misses the fault in fewer than 1 of 100 runs. It takes 10 s when it passes. One plain loop, without a second thread, showed the fault in 8 of 200 processes, always at the same call.

## Performance, before and after

| | Before | After |
|---|---|---|
| Linux, one certificate (median of the runs, taking turns) | 124.7 µs (4 runs; a fifth stopped at the fault) | 124.4 µs (5 runs) |
| Windows, one certificate (1 run) | 53.7 µs | 47.9 µs |
| Windows, all of the system's certificates, first time (2 runs) | 49.9 and 52.1 ms | 117.9 and 141.4 ms |
| Windows, the same, again (2 runs) | 40.0 and 42.5 ms | 38.1 and 39.5 ms |

Copying a certificate of a few kilobytes is too fast to measure next to reading it. The first time on Windows is slower in both runs. They compare the released Racket with our own build, which differ in more than this patch: our build may compile the libraries for this at first use. That is a guess. `all-fixes.rkt` compares two builds made the same way, and will show it. Linux doesn't use this code for connections: there, loading the certificates takes 16 ms with and without the patch.

## Alternatives and tradeoffs

- **Catch the error where the certificates are read.** It leaves OpenSSL's old error in the queue and does nothing about the second fault.
- **Memory from `malloc` with `'raw`.** It doesn't move either, but has to be freed by hand, also when something goes wrong in between.
- **Keep garbage collections out for the length of the call.** The address is stored before the call starts, so this is easy to get wrong.
- **Log a refused certificate.** It would be useful, and is not done.

The cost: by default, a refused certificate is skipped without a word. A server that depends on that one certificate is then rejected, and nothing says why. That is the safe side: no connection is trusted that wasn't before. Emptying the queue also drops any older OpenSSL error of the same system thread.

## Not tested

- A system store that really holds a certificate that OpenSSL refuses. The tests call the function directly.
- The time to load the system's certificates on macOS. The tests pass there with the patches (0 of 460,468 valid certificates refused, against 11 of 522,199 on plain 9.4), and the time to read one certificate is unchanged.
