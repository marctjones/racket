# Tests for code that nothing else ran

Written from the coverage table (issue 153). They run on any build, without the network:

    racket our-patches/tests/untested/git-checkout.rkt

    racket our-patches/tests/untested/tls-verify.rkt   # needs the openssl program

    racket our-patches/tests/untested/file-safety.rkt

A `FAIL` line marks a fault that has its own issue.

| File | What it tests | Faults it shows on 9.4 |
|---|---|---|
| `git-checkout.rkt` | `net/git-checkout` against `git` itself, over the git, smart HTTP and dumb HTTP transports | dumb HTTP from a server that closes after each answer |
| `git-checkout-hostile.rkt` | what a hostile repository or server can do to it | writes outside the target folder, installs `.git`, forwards the password on a redirect |
| `tls-verify.rkt` | which server certificates a verifying client accepts, directly, through `net/http-client` and through a proxy | an empty hostname is accepted |
| `file-safety.rkt` | atomic writes, copying and deleting trees, file locks, preferences | atomic writes and folder copies widen permissions |

A push to the branch `claude/project-thread-jhp8gx` runs them on macOS and Windows (`our-untested.yml`).
