#lang racket/base
;; Makes a table in Markdown from the results of compare.rkt: racket report.rkt [--all] [--title <text>] results.rktd ...
;; Files of the same comparison, such as from several machines of one kind, are put together.
;;
;; A difference counts when all three hold: the 95% range of the ratio of the medians (from 2,000 random resamples)
;; leaves out 1; it is at least 2%; and it is larger than the difference between the two series of the first build.
;; The same rule without its last part is applied to those two series, which says how many false alarms to expect.
(require racket/cmdline racket/file racket/list racket/string)
(define all? #f)
(define title #f)
(define files
  (command-line #:once-each
                [("--all") "every measurement, not only those that differ" (set! all? #t)]
                [("--title") text "a heading" (set! title text)]
                #:args files files))
(define rounds (append-map file->list files))
;; build -> measurement -> values
(define results (make-hash))
(define names '())  ; measurements, in order
(define builds '()) ; in order
(define units (make-hash))
(for* ([round rounds] [part round])
  (define build (car part))
  (unless (member build builds) (set! builds (append builds (list build))))
  (for ([line (cdr part)])
    (define-values (name value unit) (apply values line))
    (unless (hash-has-key? units name) (set! names (append names (list name))) (hash-set! units name unit))
    (hash-update! (hash-ref! results build make-hash) name (lambda (l) (cons value l)) '())))
(define again (findf (lambda (b) (string-suffix? b ", again")) builds))
(define base (substring again 0 (- (string-length again) (string-length ", again"))))
(define others (remove* (list base again) builds))
(define (of build name) (hash-ref (hash-ref results build) name '()))
(define (median l) (define s (sort l <)) (define n (length s))
  (if (odd? n) (list-ref s (quotient n 2)) (/ (+ (list-ref s (quotient n 2)) (list-ref s (sub1 (quotient n 2)))) 2)))
(define (resample v) (for/list ([_ (in-range (vector-length v))]) (vector-ref v (random (vector-length v)))))
;; -> (list ratio low high)
(define (ratio a b)
  (define va (list->vector a))
  (define vb (list->vector b))
  (random-seed 1)
  (define rs (sort (for/list ([_ 2000]) (/ (median (resample va)) (max 1e-9 (median (resample vb))))) <))
  (list (/ (median a) (max 1e-9 (median b))) (list-ref rs 50) (list-ref rs 1949)))
(define (clear? r) (and (or (< 1 (cadr r)) (> 1 (caddr r))) (>= (abs (- (car r) 1)) 0.02)))
(define (percent r)
  (define p (* 100 (- r 1)))
  (string-append (if (>= p 0) "+" "-") (if (< (abs p) 9.95) (real->decimal-string (abs p) 1) (number->string (inexact->exact (round (abs p))))) "%"))
(define (show x) (cond [(>= x 10000) (format "~a" (inexact->exact (round x)))] [(>= x 100) (format "~a" (inexact->exact (round x)))] [else (real->decimal-string x (if (>= x 10) 1 2))]))

(define noise (for/hash ([n names] #:when (and (pair? (of base n)) (pair? (of again n)))) (values n (ratio (of again n) (of base n)))))
;; build measurement -> (list ratio low high differs?) or #f
(define (compare b n)
  (and (pair? (of b n)) (hash-ref noise n #f)
       (let* ([r (ratio (of b n) (append (of base n) (of again n)))])
         (append r (list (and (clear? r) (> (abs (- (car r) 1)) (abs (- (car (hash-ref noise n)) 1)))))))))
(define table (for*/hash ([b others] [n names]) (values (cons b n) (compare b n))))
(define (cell b n)
  (define r (hash-ref table (cons b n)))
  (cond [(not r) ""] [(cadddr r) (format "**~a**" (percent (car r)))] [else (percent (car r))]))

(when title (printf "## ~a\n\n" title))
(printf "~a rounds. Medians; less is better. Compared with ~a. Bold: a difference by the rule in report.rkt.\n\n" (length rounds) base)
(define (geometric l) (if (null? l) 1 (exp (/ (apply + (map log l)) (length l)))))
(define (group-of n) (car (string-split n ":")))
(printf "| Group (geometric mean of the ratios) | Measurements | ~a | ~a |\n|---|---|~a---|\n" again (string-join others " | ") (string-append* (map (lambda (_) "---|") others)))
(for ([g (remove-duplicates (map group-of names))])
  (define ns (filter (lambda (n) (and (equal? g (group-of n)) (hash-ref noise n #f))) names))
  (printf "| ~a | ~a | ~a | ~a |\n" g (length ns) (percent (geometric (map (lambda (n) (car (hash-ref noise n))) ns)))
          (string-join (for/list ([b others]) (percent (geometric (for*/list ([n ns] [r (in-value (hash-ref table (cons b n)))] #:when r) (car r))))) " | ")))
(newline)
(printf "Differences found: ~a. In ~a, where there is none: ~a of ~a.\n\n"
        (string-join (for/list ([b others]) (format "~a ~a slower, ~a faster" b
                                                    (count (lambda (n) (let ([r (hash-ref table (cons b n))]) (and r (cadddr r) (> (car r) 1)))) names)
                                                    (count (lambda (n) (let ([r (hash-ref table (cons b n))]) (and r (cadddr r) (< (car r) 1)))) names))) "; ")
        again (for/sum ([(n r) noise]) (if (clear? r) 1 0)) (hash-count noise))
(printf "| | ~a | again | ~a |\n|---|---|---|~a\n" base (string-join others " | ") (string-append* (map (lambda (_) "---|") others)))
(for ([n names] #:when (and (hash-ref noise n #f)
                            (or all? (for/or ([b others]) (let ([r (hash-ref table (cons b n))]) (and r (cadddr r)))))))
  (printf "| ~a, ~a | ~a | ~a | ~a |\n" n (hash-ref units n) (show (median (append (of base n) (of again n)))) (percent (car (hash-ref noise n)))
          (string-join (for/list ([b others]) (cell b n)) " | ")))
