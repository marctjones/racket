#lang racket/base
;; Issue 133: on Windows `date-dst?` was #f all year. Needs a time zone with daylight saving time. It sets one
;; for a moment on GitHub's machines, and uses the system's own elsewhere.
(require racket/system racket/port racket/string compiler/find-exe "check.rkt")
(define here (path->complete-path (find-system-path 'run-file)))
(define (in-zone zone thunk)
  (define old (string-trim (with-output-to-string (lambda () (system "tzutil /g")))))
  (dynamic-wind (lambda () (system (format "tzutil /s \"~a\"" zone)))
                thunk
                (lambda () (system (format "tzutil /s \"~a\"" old)))))
(define (show) ; January and July 2025
  (write (for/list ([s '(1736942400 1752580800)])
           (define d (seconds->date s))
           (list (date-time-zone-offset d) (date-dst? d)))))
(define (answers)
  (define-values (sp o i e) (subprocess #f #f (current-error-port) (find-exe) here "show"))
  (begin0 (read o) (subprocess-wait sp)))
(cond
  [(equal? (current-command-line-arguments) #("show")) (show)]
  [(getenv "GITHUB_ACTIONS")
   (check-equal "Pacific time, January and July" (in-zone "Pacific Standard Time" answers) '((-28800 #f) (-25200 #t)))
   (check-equal "Sydney, January and July" (in-zone "AUS Eastern Standard Time" answers) '((39600 #t) (36000 #f)))
   (check-equal "UTC, January and July" (in-zone "UTC" answers) '((0 #f) (0 #f)))
   (finish)]
  [else
   (define l (answers))
   (check "the half of the year that is ahead has daylight saving time"
          (equal? (map cadr l) (list (> (caar l) (caadr l)) (< (caar l) (caadr l)))))
   (finish)])
