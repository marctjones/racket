# 50: killing a process group left its other processes running

Issue #50. Patch: branch `patch/50-process-group-kill` (`racket/src/rktio/rktio_process.c`; it starts at `patch/230-start-failure`, which changes the same lines).

## Problem

With `subprocess-group-enabled` on, `(subprocess-kill p #t)` ends `p` and everything it started on Unix. On Windows it ended only `p`. A program that relies on groups to clean up left processes behind.

Racket can also tie processes to its own life, through a custodian. There a process was started first and put under control afterwards, so what it started in between escaped.

## Patch

Give each new group a Windows job object, and end the job when the group is killed. A process is now created suspended, put in its job, and only then set going, so nothing can escape. This holds for both cases. The reference said that groups can't be killed on Windows, and is corrected.

## Tests, before and after

`our-patches/tests/issue-50.rkt`. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS and BC. After killing the group, or shutting down its custodian:

| Process | Without the patch | With it |
|---|---|---|
| Started by the group's first process | goes on | ends |
| The same, when the first process had already ended | goes on | ends |
| Added to the group later | goes on | ends |
| Started without a group | goes on, as it should | goes on |

The branch has a test in Racket's own suite, `subprocess.rktl`.

## Performance, before and after

Starting a program and waiting for it, median: 20.96 ms in a group without the patch and 20.94 ms with it. Without a group: 20.98 and 20.78 ms.

## Alternatives and tradeoffs

- **What changes for programs:** a process that was meant to outlive its group on Windows now ends with it, as on Unix. Start it without a group to keep it.
- **Naming the job when the process is created** (`PROC_THREAD_ATTRIBUTE_JOB_LIST`). It avoids the suspended start, but needs Windows 10 and more code.
- **Ending the job when Racket ends.** Not done: a group outlives Racket on Unix too.
- **What stays:** Racket itself may run in a job that allows no jobs inside it, which only happens before Windows 8. The group then has no job, and killing it ends the first process only.

## Not tested

The gap between start and control, which is too short to hit on purpose. That part comes from reading the code.
