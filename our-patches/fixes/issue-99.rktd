;; For all-fixes.rkt, which explains the format
#hash((name . "copy-file hangs when it cannot set permissions")
      (before . plain)
      (tests . (("tests/issue-99.rkt")))
      (timings . (("fixes/bench-issue-99.rkt")))
      (not-on . #hash((windows . "the test needs a file whose permissions this user can't set"))))
