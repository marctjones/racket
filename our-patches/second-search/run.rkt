#lang racket/base
;; racket run.rkt <group>: runs the scripts of one group one after another, each in its own process with a time limit
(require racket/path racket/port racket/system)
(define here (path-only (path->complete-path (find-system-path 'run-file)))) (current-directory here)
(define racket (let ([p (find-system-path 'exec-file)]) (if (absolute-path? p) p (find-executable-path p))))
(define group (vector-ref (current-command-line-arguments) 0))
(define jobs (cond [(equal? group "libraries") '(("lib1.rkt") ("lib2.rkt") ("lib3.rkt") ("lib4.rkt") ("run1.rkt") ("run2.rkt") ("hold1.rkt") ("hold2.rkt") ("sc.rkt"))]
 [(equal? group "third") '(("idle.rkt") ("conn.rkt") ("idx.rkt") ("scribfix.rkt" "on") ("-l-" "raco" "make" "-l" "scribble/html-render") ("idx.rkt") ("scribfix.rkt" "off") ("guistart.rkt") ("color.rkt"))]
 [else '(("calls1.rkt") ("calls2.rkt") ("web.rkt") ("pf.rkt") ("ptio.rkt") ("shared.rkt") ("dagp.rkt") ("pl.rkt") ("trip.rkt") ("issues/equal.rkt") ("issues/json.rkt") ("issues/splay.rkt") ("issues/tr.rkt") ("issues/small.rkt") ("issues/static.rkt" "racket") ("issues/editor.rkt"))]))
(printf "~a ~a, ~a processors\n" (system-type) (system-type 'arch) (dynamic-require 'racket/future 'processor-count (lambda () (lambda () '?))))
(for ([j jobs])
  (printf "\n===== ~a\n" j) (flush-output)
  (define (go secs . args) ; output straight to ours; the process is ended after `secs`
    (define-values (p o i e) (apply subprocess (current-output-port) #f 'stdout racket args)) (close-output-port i)
    (unless (sync/timeout secs p) (printf "STOPPED after ~a s\n" secs) (flush-output) (subprocess-kill p #t)) (subprocess-wait p))
  (unless (equal? (car j) "-l-") (go 120 "-l-" "raco" "make" (car j))) (apply go 130 j))
