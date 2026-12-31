;; For all-fixes.rkt, which explains the format
#hash((name . "place-break on a finished place writes into another file")
      (before . plain)
      (tests . (("tests/issue-101.rkt")))
      (timings . (("fixes/bench-issue-101.rkt")))
      (not-on . #hash((windows . "the handle of a place is an event there, not a file descriptor"))))
