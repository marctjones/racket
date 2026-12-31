#lang racket/base
;; time to color a whole file in the DrRacket editor class
(require racket/gui/base framework racket/class profile racket/list)
(define (ms) (current-inexact-monotonic-milliseconds))
(define (go n) (define t (new racket:text%)) (send t insert (apply string-append (for/list ([i n]) "(define (f x) (+ x 1)) ; hi\n"))) (define t0 (ms)) (send t freeze-colorer) (send t thaw-colorer) (- (ms) t0))
(void (go 100))
(for ([n '(500 1000 2000 4000)]) (printf "~a lines: ~a ms\n" n (round (go n))) (flush-output))
(define s (open-output-string))
(parameterize ([current-output-port s]) (profile-thunk (lambda () (go 1000)) #:delay 0.001))
(define rows (for*/list ([l (regexp-split #rx"\n" (get-output-string s))] [m (in-value (regexp-match #px"^ *\\[\\d+\\]\\s+(\\d+)\\([\\d.]+%\\)\\s+(\\d+)\\(([\\d.]+)%\\)\\s+(\\S.*)$" l))] #:when m) (list (string->number (cadddr m)) l)))
(for ([r (take (sort rows > #:key car) (min 14 (length rows)))]) (displayln (cadr r)))
