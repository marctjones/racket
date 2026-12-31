;; For all-fixes.rkt, which explains the format
#hash((name . "opt/c: listof and cons/c are never optimized, and a recursive contract does not end")
      (before . plain)
      (tests . (("tests/issue-385.rkt")))
      (timings . (("fixes/bench-issue-385.rkt"))))
