# Looking for faults on macOS and Windows

`racket run.rkt <group>` runs one group of scripts, each in its own process with a time limit, and prints what they print.
The workflow `platform-bugs.yml` runs every group with the official Racket 9.4 when this branch is pushed.

- `fuzz`: random tests against simpler models, Python, and the interpreter
- `issues`: the reproduction scripts of the issues of this repository (`issues/`) and of the code review (`repros/`)
- `probe`: files, processes, network, time zones, leaks and idle processor time (`probe/`)
- `win`: tests of suspected Windows faults, numbered by issue (`win/`)
- `heap`: the probes again, with the system's checks on C allocations (page heap on Windows, malloc checks on macOS)
- `time`: speed of basic operations and the scripts of the performance issues, one at a time
- `gui`: drawing, shipped libraries, leaks of windows and controls, and repainting (`gui/`)
