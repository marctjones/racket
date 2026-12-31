F='/tmp/p/notes/our-patches/fixes/'
def w(n,s): open(F+'issue-%s.md'%n,'w').write(s.lstrip('\n'))
def d(n,name,tests,timings,noton='(unix . "Windows only") (macosx . "Windows only")'):
    q=lambda l:' '.join('("%s")'%x for x in l)
    open(F+'issue-%s.rktd'%n,'w').write('#hash((name . "%s")\n      (before . plain)\n      (tests . (%s))\n      (timings . (%s))\n      (not-on . #hash(%s)))\n'%(name,q(tests),q(timings),noton))
two='Windows Server 2022, plain 9.4 and patched built on the same machine'
w(227,'''
# 227: another process could take a Windows server's connections

Issue #227. Patch: branch `patch/227-exclusive-listener` (`racket/src/rktio/rktio_network.c`).

## Problem

On Windows a second process could listen on the port of a Racket server and get its connections. There were two ways:

- **A listener with `reuse?` as `#t`.** Racket set `SO_REUSEADDR`. On Unix that only ignores connections that are still closing. On Windows it lets any other process that sets it too share the port at the same time. Racket's web server and many programs use `reuse?`.
- **A listener for all addresses, with any `reuse?`.** Another process could listen on the same port of `127.0.0.1`. Windows gives a connection to the more specific listener, so it took all local ones.

## Patch

Every TCP listener on Windows sets `SO_EXCLUSIVEADDRUSE`, and none sets `SO_REUSEADDR`. `reuse?` then has no effect there, and the reference for `tcp-listen` says so. UDP is left as it was, because sharing a port has uses there, such as multicast.

## Tests, before and after

`our-patches/tests/issue-227.rkt`. '''+two+''', Racket CS and BC with the same results:

| Racket's listener | Other process, with `reuse?` | Without the patch | With it |
|---|---|---|---|
| `127.0.0.1`, `reuse?` `#f` | `127.0.0.1` | refused | refused |
| all addresses, `reuse?` `#f` | `127.0.0.1` | took 10 of 10 connections | refused |
| `127.0.0.1`, `reuse?` `#t` | `127.0.0.1` | could listen | refused |
| all addresses, `reuse?` `#t` | `127.0.0.1` | took 10 of 10 connections | refused |
| all addresses, `reuse?` `#t` | all addresses | could listen | refused |

A server must also be able to start again at once. It can: a new listener on the port of a closed one worked 60 of 60 times without the patch and with it. Accepted connections were still open, closed first by the server, or closed first by the client.

Before the patch was written, a script without Racket (Python) tried all combinations of the options on Windows Server 2022, Windows Server 2025 and Windows 11 ARM64. All three gave the same answers.

The branch has a test in Racket's own suite, `file.rktl`.

## Performance, before and after

Medians, Racket CS on Windows Server 2022:

| Operation | Without | With |
|---|---|---|
| Listen on 127.0.0.1 and close | 79.6 µs | 79.1 µs |
| Listen on all addresses and close | 143 µs | 146 µs |
| Connect, accept and close | 2.7 to 3.6 ms | 2.8 to 3.3 ms |

No difference that is larger than the spread between runs.

## Alternatives and tradeoffs

- **Dropping `SO_REUSEADDR` only.** Closes the first way and not the second.
- **`SO_EXCLUSIVEADDRUSE` only if `reuse?` is `#f`.** Microsoft's documentation says that an exclusive listener may not be replaceable while its old connections are active, which would be a reason for this. It didn't happen in any of the tests.
- **What changes for programs:** two processes that shared a port on purpose now get an error. A listener for all addresses is also refused when another program already listens on one address with that port. Before, it started and silently missed those connections.

## Not tested

A process of another user, and Windows 10.
''')
d(227,"another process can take a Windows server's connections",['tests/issue-227.rkt'],['fixes/bench-issue-227.rkt'],'(macosx . "Windows only") (unix . "Windows only")')
w(209,'''
# 209: a bad memory access ended Racket on 64-bit Windows

Issue #209. Patch: branch `patch/209-invalid-memory` (`racket/src/ChezScheme/c/schsig.c`). Racket CS only.

## Problem

When a program reads memory that it may not, through the foreign interface or an unsafe operation, Racket CS raises the exception "invalid memory reference". On Windows x64 the process could end instead, with code c0000005. No handler ran, and output still in Racket's buffers was lost.

Windows looks for a handler by walking up the stack, and needs a table for each function on the way. Code that Racket generates has no such table. Windows then takes its frame for a much simpler one, and finds the next only if nothing else is on the stack there. A fault in a C function that Racket calls never got through. A fault in the generated code itself did or didn't, depending on the program: Racket's release for Windows ended for all the cases in the issue, and the build measured here only for the C function.

## Patch

Racket on Windows ARM64 already uses another mechanism, a vectored handler, which Windows calls before it looks at the stack. The patch uses it on x64 too.

Such a handler also sees faults that a C function means to catch itself. So the patch first walks the C functions that were called since the last generated code, by their tables, and stays out of the way if one of them has a handler.

## Tests, before and after

`our-patches/tests/issue-209.rkt`, each case in a process of its own. '''+two+''', Racket CS:

| Case | Without the patch | With it |
|---|---|---|
| `ptr-ref` and `ptr-set!` of address 8, `unsafe-car` of a number | exception | exception |
| `strlen` of address 8 | ended, c0000005 | exception |
| `ptr-ref` in a callback from `qsort` | exception | exception |
| 5,000 faults with collections between them | 5,000 exceptions | 5,000 exceptions |
| `IsBadReadPtr`, which causes a fault and catches it itself | `#t` | `#t` |

Under Wine, with a build by the MinGW compiler, the first case ended the process without the patch, and all pass with it except `IsBadReadPtr`: Wine doesn't announce its own handlers in the tables.

The branch has a test in Racket's own suite, `foreign-test.rktl`.

## Performance, before and after

Medians, same machine:

| Operation | Without | With |
|---|---|---|
| Call of `strlen` | 8.4 ns | 8.2 ns |
| `ptr-ref` | 1.4 ns | 1.4 to 1.6 ns |
| Raise and catch a Racket exception | 309 ns | 310 ns |
| `IsBadReadPtr` of a bad address | 1.45 µs | 1.54 µs |

Only a fault pays, by about 0.1 µs when a C function catches it itself.

## Alternatives and tradeoffs

- **Tables for generated code.** Windows accepts them for code made at run time. This is the full answer, and would let debuggers show Racket's stack too. It needs work in the compiler for each kind of frame.
- **Taking every fault, as on ARM64.** Simpler, but breaks C libraries that catch their own.
- **What stays:** if a C function has a handler that turns the fault down, or a check for overwritten stack memory, which looks the same in the tables, the process still ends. That is no worse than before.
- After such an exception Racket's memory may be damaged, as on the other systems. The exception is for reporting and saving, not for going on as if nothing had happened.

## Not tested

Racket BC still ends for all these cases, before and after: it has no such exception on any system. The 32-bit version is unchanged, since Windows finds handlers in another way there.
''')
d(209,"a bad memory access in C code ends Racket on Windows x64",['tests/issue-209.rkt'],['fixes/bench-issue-209.rkt'],'(unix . "Windows only") (macosx . "Windows only")')
w(213,'''
# 213: loading the system's certificates lost memory

Issue #213. Patch: branch `patch/213-certificate-memory` (`racket/collects/openssl/private/`). It starts at the branch for issue 91, because both change the same lines.

## Problem

To check a server's certificate, Racket on Windows and macOS copies the system's certificates into OpenSSL. OpenSSL counts the references to each. `X509_STORE_add_cert` adds a reference for the store, and the one that Racket got when it made the certificate was never given back. So the certificates stayed in memory after the connection was closed.

A program that makes a new secure context for each connection lost 3.4 MB every time on Windows.

## Patch

Call `X509_free` after `X509_STORE_add_cert`. The store keeps its own reference, so the certificate lives as long as the context.

## Tests, before and after

`our-patches/tests/issue-213.rkt` loads the certificates into 40 contexts, and lets go of each:

| '''+two+''' | Lost for each load |
|---|---|
| Racket CS, without the patch | 3,381 KB |
| Racket CS, with it | @CS213@ |
| Racket BC, without the patch | 3,377 KB |
| Racket BC, with it | @BC213@ |

macOS has the same fault, with 0.9 MB for each load measured in the issue. @MAC213@

The branch has a test in Racket's own suite, `openssl/cert-memory.rkt`.

## Performance, before and after

Loading the certificates once, median: 26.5 ms without the patch and 26.9 ms with it. The spread between runs is as large.

## Alternatives and tradeoffs

- **One store for all contexts.** It would also save the 27 ms for each context. But contexts can be changed separately, and certificates that are added to the system later would be missed.
- **Letting the garbage collector release each certificate.** Not needed, because it's clear when Racket is done with one.

## Not tested

A certificate store with a certificate that OpenSSL refuses to add. By OpenSSL's rules the caller's reference stays the caller's then too, so the patch is right for that case.
''')
d(213,"loading the system's certificates loses memory",['tests/issue-213.rkt'],['fixes/bench-issue-213.rkt'],'(unix . "Windows and macOS only")')
w(133,'''
# 133: `date-dst?` was always `#f` on Windows

Issue #133. Patch: branch `patch/133-date-dst` (`racket/src/rktio/rktio_time.c`).

## Problem

`(date-dst? (seconds->date s))` was `#f` all year on Windows, although the offset and the name of the time zone were right for daylight saving time. The code found out which half of the year it was, used that for the offset and the name, and forgot the flag.

## Patch

One line sets the flag.

## Tests, before and after

`our-patches/tests/issue-133.rkt`, offset in seconds and flag for January and July 2025. '''+two+''', Racket CS and BC:

| Time zone | Without the patch | With it |
|---|---|---|
| Pacific | -28800 `#f`, -25200 `#f` | -28800 `#f`, -25200 `#t` |
| Sydney | 39600 `#f`, 36000 `#f` | 39600 `#t`, 36000 `#f` |
| UTC | 0 `#f`, 0 `#f` | 0 `#f`, 0 `#f` |

The script changes the machine's time zone, so it does that only on GitHub's machines. Elsewhere it uses the one that is set. The branch has a test in Racket's own suite, `date.rktl`.

## Performance, before and after

`seconds->date`, median: 1.57 µs without the patch, 1.58 µs with it.

## Alternatives and tradeoffs

None worth naming. A program that worked around the fault by comparing offsets still works.

## Not tested

Time zones whose winter time is the exception, such as Ireland's in some databases. Windows treats Irish summer time as daylight saving time.
''')
d(133,"date-dst? is always #f on Windows",['tests/issue-133.rkt'],['fixes/bench-windows-calls.rkt'])
w(134,'''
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

`our-patches/tests/issue-134.rkt`. '''+two+''', handles left by each subprocess:

| Case | Without, CS | Without, BC | With, CS | With, BC |
|---|---|---|---|---|
@T134@

The branch has a test in Racket's own suite, `subprocess.rktl`. The faults in the socket table have no test of their own: whether they show depends on what the memory held before.

## Performance, before and after

A subprocess whose output is read, median: 20.5 ms without the patch, 20.2 ms with it.

## Alternatives and tradeoffs

- **Closing the thread's handle right after it starts.** It is needed later, to stop a read that never ends.

## Not tested

Consoles, which use the same thread for reading.
''')
d(134,"handles stay open for every pipe on Windows",['tests/issue-134.rkt'],['fixes/bench-windows-calls.rkt'])
w(135,'''
# 135 and 214: `directory-list` on Windows missed an entry and lost memory

Issues #135 and #214. Patch: branch `patch/135-directory-list` (`racket/src/rktio/rktio_fs.c`).

## Problem

- **A missing entry.** Windows returns the first entry together with the search. Racket had a flag for "this one hasn't been used yet", which was never set. It held whatever the memory held before, often 0, and then the entry was skipped. In most folders the first entry is `.`, which is left out anyway. The root of a drive has no `.`, so a real file or folder was missing.
- **An empty drive** raised an error, because Windows reports "file not found" when there is nothing at all.
- **Memory.** The search pattern was never freed, about 150 bytes for each call, or more for a long path.

## Patch

Set the flag, take "file not found" for an empty list if the folder exists, and free the pattern, and the path of a link that was followed.

## Tests, before and after

`our-patches/tests/issue-135.rkt`. '''+two+'''. Calls of 500 that gave a wrong list:

| Folder | Without, CS | Without, BC | With, both |
|---|---|---|---|
| `C:\\` | 0 | 484 | 0 |
| `D:\\` | 0 | 500 | 0 |
| a new drive with one file | 0 | 500 | 0 |
| an empty drive | error | error | empty list |
| bytes lost for each call | 150 | 149 | 0 |
| bytes lost for a call that fails | 151 | 151 | 0 |

In Racket CS it is chance whether the first fault shows. In this run it didn't. An earlier one, in the issue, missed an entry of `D:\\` in 1,949 of 2,000 calls with Racket CS.

The branch has a test in Racket's own suite, `file.rktl`.

## Performance, before and after

`directory-list` of 100 files, median: 87.7 µs without the patch, 87.6 µs with it.

## Alternatives and tradeoffs

None worth naming. A folder that doesn't exist is still an error.

## Not tested

Network drives.
''')
d(135,"directory-list on Windows misses the first entry of a root, and loses memory",['tests/issue-135.rkt'],['fixes/bench-windows-calls.rkt'])
w(136,'''
# 136: a short sleep left Windows' timer at a high rate

Issue #136. Patch: branch `patch/136-timer-rate` (`racket/src/rktio/rktio_poll_set.c`).

## Problem

Windows normally wakes programs every 15.6 ms. For a sleep under 32 ms Racket asks for a faster timer, and withdraws that afterwards. Windows wants the same number in both calls. Racket computed it in two ways, a quarter of the time and half of it, so for 8 to 31 ms the numbers differed and the request stayed. The timer then ran at up to 1,000 times a second for as long as Racket did, which costs power.

## Patch

One function computes the number for both calls.

## Tests, before and after

`our-patches/tests/issue-136.rkt` counts the requests that are still open after 20 sleeps. '''+two+''', Racket CS and BC:

| Length of the sleep | Without the patch | With it |
|---|---|---|
| 1, 4 and 40 ms | 0 | 0 |
| 8, 12, 16, 20 and 28 ms | 20 | 0 |

The branch has a test in Racket's own suite, `thread.rktl`.

## Performance, before and after

| Medians, Racket CS | Without | With |
|---|---|---|
| `(sleep 0.001)` | 1.02 ms | 1.02 ms |
| `(sleep 0.01)` | 10.7 ms | 10.2 ms |

## Alternatives and tradeoffs

- **A timer of high resolution** (`CREATE_WAITABLE_TIMER_HIGH_RESOLUTION`, since Windows 10 1803), which needs no request at all. Better, but it changes how Racket waits.
- **What changes for programs:** some may have had exact longer sleeps by accident, because an earlier short one left the timer fast. A sleep of 32 ms or more can now be up to 15.6 ms late again, as intended.

## Not tested

The effect on a battery.
''')
d(136,"a short sleep leaves Windows' timer at a high rate",['tests/issue-136.rkt'],['fixes/bench-windows-calls.rkt'])
w(137,'''
# 137: output that isn't UTF-8 went wrong in a Windows console

Issue #137. Patch: branch `patch/137-console-bytes` (`racket/src/rktio/rktio_fd.c`).

## Problem

Racket converts what it writes to a console from UTF-8 to Windows' 16-bit characters, and counts first how many there will be. For bytes that aren't UTF-8, Windows can make more characters than Racket counted. Then:

- **Windows refused**, and Racket wrote its replacement character over the first two bytes of the program's own byte string, and an undefined character to the console.
- **Bytes were lost.** Racket wrote at most 1,024 characters at a time, but reported more bytes as written than it had converted.

A third slip nearby: when Windows has too little memory for a write, the code that keeps CR and LF together compared one byte with both.

## Patch

Make room for one character for each byte, which is always enough. Report the bytes that were really converted. Compare the two bytes next to each other.

## Tests, before and after

`our-patches/tests/issue-137.rkt` writes to a real console and reads the screen. '''+two+''', Racket CS and BC:

| Case | Without the patch | With it |
|---|---|---|
| Bytes `C0 80 61 62 63` on the screen | `\ufffdbc` | `\ufffd\ufffdabc` |
| The byte string `C0 80` after writing it | @B137@ | unchanged |
| 1,500 bytes `FF` in one write, reported as written | 1,500, of which 476 were lost | 1,024, and the rest with the next write |
| Valid UTF-8 | right | right |

The branch has a test in Racket's own suite, `port.rktl`.

## Performance, before and after

Not measured. The buffer for a write is larger, at most 8 KB instead of 2 KB, and lives for one call.

## Alternatives and tradeoffs

- **Asking Windows first how many characters there will be.** A second conversion for every write.
- **UTF-8 as the console's own encoding.** Changes the console for other programs, and older versions of Windows have faults there.

## Not tested

A console with too little memory for a write, which is when the third slip matters.
''')
d(137,"output that isn't UTF-8 goes wrong in a Windows console",['tests/issue-137.rkt'],[])
w(138,'''
# 138: a Windows process that ended with 259 looked as if it still ran

Issue #138. Patch: branch `patch/138-exit-code-259` (`racket/src/rktio/rktio_process.c`).

## Problem

Windows gives the exit code of a process that still runs as 259. A process can also end with 259. Racket couldn't tell the two apart: `subprocess-status` stayed `'running`, and waiting for the process never ended and kept a processor busy.

## Patch

If the code is 259, ask Windows whether the process has ended (`WaitForSingleObject` without waiting). If it has, read the code again, because it may have ended between the two questions.

## Tests, before and after

`our-patches/tests/issue-138.rkt`. '''+two+''', Racket CS and BC:

| Case | Without the patch | With it |
|---|---|---|
| Wait for a process that ends with 259 | never ends | ends |
| Its status | `'running` | 259 |
| Status of one that ends with 0 or 7, still runs, or is killed | right | right |

The branch has a test in Racket's own suite, `subprocess.rktl`.

## Performance, before and after

`subprocess-status` of a process that runs, median: 0.31 µs without the patch, 0.51 µs with it. That is the second question. It isn't asked for a process that has ended.

## Alternatives and tradeoffs

- **Asking only whether the process has ended.** One question while it runs, two after. Needs a handle with the right to wait, which one from `shell-execute` might not have. The patch falls back on the old answer there.

## Not tested

Processes started by `shell-execute`.
''')
d(138,"a Windows process that ends with 259 looks as if it still runs",['tests/issue-138.rkt'],['fixes/bench-windows-calls.rkt'])
w(139,'''
# 139: long links and small leaks on Windows

Issue #139. Patch: branch `patch/139-small-windows-faults` (`racket/src/rktio/rktio_fs.c`).

## Problem

- **`resolve-path` ignored long links.** For a link with a target of more than about 250 characters it returned the link itself, without an error. Windows reports a buffer that is too small in two ways, and Racket knew only one.
- **Leaks.** Asking about a link lost a copy of its path, and a rename that failed because the target exists lost the path too.

## Patch

Enlarge the buffer for both errors, and free the copies.

Two other points in the issue have no patch:

- **`#:replace-permissions?`** can't make a read-only file writable. Opening such a file fails first, as it does on Unix, so the line that looked wrong is never reached.
- **Two programs that append to one file** overwrite each other. The reference describes `'append` on Windows as a move to the end when the file is opened. Changing that would be a new behaviour, and needs a decision.

## Tests, before and after

`our-patches/tests/issue-139.rkt`. '''+two+'''. Racket CS and BC agree on the links:

| Case | Without the patch | With it |
|---|---|---|
| `resolve-path`, target of 100 characters | right | right |
| `resolve-path`, target of 300, 700 or 2,000 characters | the link itself | right |
@T139@

The branch has a test in Racket's own suite, `file.rktl`.

## Performance, before and after

| Medians, Racket CS | Without | With |
|---|---|---|
| `file-exists?` of a link | 63.5 µs | 62.9 µs |
| `resolve-path` of a short link | 26.6 µs | 26.5 µs |

## Alternatives and tradeoffs

- **A buffer of 16 KB from the start**, the most that Windows allows for a link. No loop, but much more memory for the usual short link.

## Not tested

Links to network folders.
''')
d(139,"long links and small leaks on Windows",['tests/issue-139.rkt'],['fixes/bench-windows-calls.rkt'])
w(211,'''
# 211: an empty environment gave a Windows subprocess random memory

Issue #211. Patch: branch `patch/211-empty-environment` (`racket/src/rktio/rktio_envvars.c`).

## Problem

Windows takes the environment variables of a new process as one block that ends with two zeros. Each variable brings one, and Racket added one more. Without any variables there was only that one. Windows went on reading after the end of the block, and took what it found for variables. Often it refused to start the process, which Racket shows as a process that ended with -1.

## Patch

Always make room for two zeros and write both.

## Tests, before and after

`our-patches/tests/issue-211.rkt` starts `cmd /c set` 200 times without variables. '''+two+''':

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
''')
d(211,"an empty environment gives a Windows subprocess random memory",['tests/issue-211.rkt'],[])
w(132,'''
# 132: waiting on many Windows processes wrote past an array

Issue #132. No branch of its own: `patch/62-many-handles` replaces the code that had this fault. The [write-up for issue 62](issue-62.md) explains the patch and has the timings.

## Problem

Before it sleeps, Racket copied the handles of processes, pipes and sockets into one of three arrays. It chose the array by the number of sockets alone. With one socket waiting to write and more than 31 processes, the copy went past the end of an array with 32 places, and Racket could crash.

## Patch

With the patch for issue 62 there is one list of handles, which is made to measure for each sleep.

## Tests, before and after

`our-patches/tests/issue-132.rkt` waits on a socket and a number of subprocesses. '''+two+''':

| Subprocesses | Without, CS | Without, BC | With, both |
|---|---|---|---|
@T132@
''')
d(132,"waiting on many Windows processes writes past an array",['tests/issue-132.rkt'],[])
