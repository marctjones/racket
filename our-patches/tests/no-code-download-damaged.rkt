#lang racket/base
;; Test for a config.rktd with a mistake in it: code downloads are refused.
;; `git-checkout` is for a wrong value of the switch. The address is a closed port of this machine, so an
;; attempt that isn't refused fails as a network error. `check` is for a file that can't be read at
;; all: net/git-checkout doesn't load with such a file, so this asks the switch itself.
;; Run by run.sh:  racket no-code-download-damaged.rkt git-checkout|check
(define mode (vector-ref (current-command-line-arguments) 0))
(define message
  (with-handlers ([exn:fail? exn-message])
    (case mode
      [("git-checkout")
       ((dynamic-require 'net/git-checkout 'git-checkout)
        "127.0.0.1" "x/y" #:dest-dir #f #:port 1 #:transport 'git #:status-printf void)]
      [("check")
       ((dynamic-require 'net/no-code-download 'check-code-download-allowed!) 'check)]
      [else (error "unknown mode" mode)])
    "not refused"))
(define ok? (regexp-match? #rx"annot be downloaded" message))
(printf "~a a mistake in config.rktd, ~a (~a)\n" (if ok? "ok  " "FAIL") mode message)
(exit (if ok? 0 1))
