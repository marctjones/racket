# 134: handles stayed open for every pipe on Windows

Issue #134. Patch: branch `patch/134-handle-leaks` (`racket/src/rktio/rktio_fd.c` and `rktio_network.c`).

## Problem

On Windows Racket reads and writes a pipe with a system thread. When the pipe was closed, the handle of the reading thread stayed open, and so did a semaphore of the writing one. Every subprocess whose output was read left two behind. A program that runs for long and starts many processes keeps growing.

Two faults nearby in `rktio_network.c`:

- The table of open sockets was enlarged without clearing the new places. Random contents look like sockets, so the table could double with each new connection until memory ran out, and at the end Racket closed whatever the places held. The issue has a run that shows this with Windows' heap checker.
- Closing a socket took success for failure and the other way around when it stored the system's error.

## Patch

Close the two handles, clear the table, and turn the test around.

## Tests, before and after

`our-patches/tests/issue-134.rkt`. Windows Server 2022, plain 9.4 and patched built on the same machine, handles left by each subprocess:

| Case | Without, CS | Without, BC | With, CS | With, BC |
|---|---|---|---|---|
| Output not read | 0 | 0 | 0 | 0 |
| Output read | 2.0 | 2.0 | 0 | 0 |
| Input given | 2.0 | 2.0 | 0 | 0 |
| A TCP connection, for comparison | 0 | 0 | 0 | 0 |

The branch has a test in Racket's own suite, `subprocess.rktl`. The faults in the socket table have no test of their own: whether they show depends on what the memory held before.

## Performance, before and after

A subprocess whose output is read, median: 20.5 ms without the patch, 20.2 ms with it.

## Alternatives and tradeoffs

- **Closing the thread's handle right after it starts.** It is needed later, to stop a read that never ends.

## Not tested

Consoles, which use the same thread for reading.
