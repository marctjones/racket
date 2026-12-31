# 211: an empty environment gave a Windows subprocess random memory

Issue #211. Patch: branch `patch/211-empty-environment` (`racket/src/rktio/rktio_envvars.c`).

## Problem

Windows takes the environment variables of a new process as one block that ends with two zeros. Each variable brings one, and Racket added one more. Without any variables there was only that one. Windows went on reading after the end of the block, and took what it found for variables. Often it refused to start the process, which Racket shows as a process that ended with -1.

## Patch

Always make room for two zeros and write both.

## Tests, before and after

`our-patches/tests/issue-211.rkt` starts `cmd /c set` 200 times without variables. Windows Server 2022, plain 9.4 and patched built on the same machine:

| Racket | Wrong without the patch | With it |
|---|---|---|
| CS | 54 of 200 | 0 |
| BC | 55 of 200 | 0 |

The branch has a test in Racket's own suite, `subprocess.rktl`.

## Performance, before and after

Two bytes more for each subprocess. Starting one takes 20 ms, without the patch and with it.

## Alternatives and tradeoffs

- **Adding `SystemRoot` when it is missing**, as some other languages do, because many programs need it. That would be a change of what a program asked for, and isn't part of this fix.

## Not tested

Programs that need `SystemRoot`. They still fail without it, for their own reasons.
