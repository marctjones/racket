# <number>: <what was wrong, in a few words>

Issue #<number>. Patch: `<file>`, commit "<first line>". Pull request #<number>.

## Problem

What goes wrong, for whom, since when, and why. A few lines of code that show it.

## Patch

What it changes, and why it works.

## Tests, before and after

The test, what it prints without the patch and with it, and what else was run.

## Performance, before and after

The table that `before-after.rkt` prints, the machine, and what the differences mean. The two builds
have the same configuration, and differ in the patch only.

## Alternatives and tradeoffs

Other ways, and why not. What the patch costs: behaviour that changes, distance from Racket's own source.

## Not tested

Systems, configurations and cases that were not run.

---

Leave this out of the write-up: next to it goes `issue-<number>.rktd` with the test and timing, so that they run on Linux, macOS and Windows.
`all-fixes.rkt` explains the format.
