;; For all-fixes.rkt, which explains the format
#hash((name . "a direct call skips the #:rest contract when optional arguments are left out")
      (before . plain)
      (tests . (("tests/issue-275.rkt")))
      (timings . (("fixes/bench-issue-275.rkt"))))
