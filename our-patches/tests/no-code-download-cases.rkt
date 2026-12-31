#lang racket/base
;; Every case of no-code-download.rkt and no-code-download-damaged.rkt, for the switch in config.rktd and issue 97.
;;   racket no-code-download-cases.rkt
(require racket/file "with-programs.rkt")
(with-scratch
 (lambda (dir)
   (define (try file argument config)
     (define folder (make-temporary-file "config~a" 'directory dir))
     (display-to-file config (build-path folder "config.rktd"))
     (run-case file (list argument) (hash "PLTCONFIGDIR" folder)))
   (try "no-code-download.rkt" "on" "#hash((catalogs . ()) (code-download-disabled . #t))")
   (try "no-code-download.rkt" "off" "#hash((catalogs . ()))")
   (try "no-code-download-damaged.rkt" "git-checkout" "#hash((catalogs . ()) (code-download-disabled . true))") ; should be #t
   (try "no-code-download-damaged.rkt" "check" "#hash((catalogs . ())")))
(finish)
