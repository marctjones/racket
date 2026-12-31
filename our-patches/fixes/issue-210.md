# 210: an argument for a batch file could run a command

Issue #210. Patch: branch `patch/210-batch-arguments` (`racket/src/rktio/rktio_process.c`).

## Problem

Windows runs a `.bat` or `.cmd` file with `cmd.exe`, which reads the arguments by rules of its own. Racket quoted them only for ordinary programs. An argument such as `"&echo RAN&rem ` therefore ran `echo RAN`. Many tools are batch files on Windows, `npm.cmd` for example, so a program that passes on a name or a title from outside could be made to run anything. Rust, Node.js, PHP and others had the same fault (CVE-2024-24576 in Rust).

## Patch

When the program is a `.bat` or `.cmd` file, start the system's own `cmd.exe` with a command line that is quoted for it:

- an argument with any unusual character goes in quotes, and a quote inside it is doubled;
- `%` is kept from naming a variable, and `!` is switched off;
- an argument with a line end is refused with an error, because nothing can protect it.

`'exact` still passes a command line as it is. The reference is corrected.

## Tests, before and after

`our-patches/tests/issue-210.rkt`: 14 hostile arguments, for a `.bat` and a `.cmd` file. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS and BC:

| | Without the patch | With it |
|---|---|---|
| Arguments with a quote and `&` or `|` | ran the command | text |
| `%OS%` | `Windows_NT` | `%OS%` |
| `>out.txt` | wrote a file | text |
| An argument with a line end | no error | error |
| A batch file in a folder with special characters | not found | runs |
| Ordinary arguments, passed on by the file to a program | arrive | arrive |

The branch has a test in Racket's own suite, `subprocess.rktl`.

## Performance, before and after

Running a batch file, median: 24.4 ms without the patch and 24.1 ms with it.

## Alternatives and tradeoffs

- **What changes for programs:** a batch file that shows its arguments, or compares them as text, can see quotes that weren't there. `%~1` removes them, as usual in batch files. A program that relied on `%NAME%` being replaced must now use `getenv`. One that did its own quoting must use `'exact`.
- **Refusing to run batch files directly,** as Node.js does unless its `shell` option is on. Safer still, but breaks every call that is fine today.
- **What stays:** a batch file that uses its arguments carelessly, such as `echo %~1` without quotes, can still run a part of one. Only its author can prevent that. The same holds for a program that calls `cmd.exe` or `system` itself.

## Not tested

Windows 10 and 11, and other command processors set through `COMSPEC`: the patch always takes the system's own.
