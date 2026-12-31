#lang racket/base
;; Test for a config.rktd that can't be read: code downloads are refused. The address is a closed port
;; of this machine, so an attempt that isn't refused fails as a network error.
;; Run by run.sh:  racket no-code-download-damaged.rkt
(require net/git-checkout racket/string)
(define message
  (with-handlers ([exn:fail? exn-message])
    (git-checkout "127.0.0.1" "x/y" #:dest-dir #f #:port 1 #:transport 'git)
    "no error"))
(define ok? (string-contains? message "cannot be downloaded"))
(printf "~a git-checkout with a damaged config.rktd (~a)\n" (if ok? "ok  " "FAIL") message)
(exit (if ok? 0 1))
