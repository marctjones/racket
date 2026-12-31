;; No timings: without the fix the ports crash. issue-3.md compares them with Racket's own ports.
#hash((name . "unsafe-socket->port crashes, and a blocking socket stops all of Racket")
      (before . plain)
      (tests . (("fixes/issue-3.rkt")))
      (timings . ()))
