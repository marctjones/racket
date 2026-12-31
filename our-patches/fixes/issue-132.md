# 132: waiting on many Windows processes wrote past an array

Issue #132. No branch of its own: `patch/62-many-handles` replaces the code that had this fault. The [write-up for issue 62](issue-62.md) explains the patch and has the timings.

## Problem

Before it sleeps, Racket copied the handles of processes, pipes and sockets into one of three arrays. It chose the array by the number of sockets alone. With one socket waiting to write and more than 31 processes, the copy went past the end of an array with 32 places, and Racket could crash.

## Patch

With the patch for issue 62 there is one list of handles, which is made to measure for each sleep.

## Tests, before and after

`our-patches/tests/issue-132.rkt` waits on a socket and a number of subprocesses. Windows Server 2022, plain 9.4 and patched built on the same machine:

| Subprocesses | Without, CS | Without, BC | With, both |
|---|---|---|---|
| 20 | waits | waits | waits |
| 40 | the process ends, `c0000374` | the process ends, `c0000374` | waits |
| 60 | the process ends, `c0000374` | the process ends, `c0000374` | waits |
