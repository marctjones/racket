#lang racket/base
;; Makes one table from the results that all-fixes.rkt wrote on several systems: a row for each fix, a column for
;; each system. Then every timing, for the details.
;;   racket table.rkt <results.rktd> ...
;; Files of the same system are put together.
;; The exit status is 0 when every test that ran fails before its fix and passes after it.
;;
;; A difference counts as larger than the noise when it is unlikely to be chance (rank sum test, p < 0.01), at least
;; 5% (two builds of nearly the same source differ by up to 3% here and there, for no reason in the source), and larger than
;; twice the difference between the two sets of runs of the same build.
(require racket/list racket/math racket/string)

(define systems
  (for/list ([g (in-list (group-by (lambda (r) (hash-ref r 'system))
                                   (sort (for/list ([f (in-vector (current-command-line-arguments))]) (call-with-input-file f read))
                                         string<? #:key (lambda (r) (hash-ref r 'system)))))])
    (hash 'system (hash-ref (first g) 'system)
          'fixes (append-map (lambda (r) (hash-ref r 'fixes)) g))))

;; ---------------------------------------- statistics

(define (median l)
  (define s (sort l <)) (define n (length s))
  (if (odd? n) (list-ref s (quotient n 2)) (/ (+ (list-ref s (quotient n 2)) (list-ref s (sub1 (quotient n 2)))) 2)))
(define (change a b) (if (zero? (median b)) 0 (- (/ (median a) (median b)) 1)))

;; Mann-Whitney's rank sum test, two sided, with the normal approximation: how likely such ranks are by chance
(define (p-value a b)
  (define-values (n m) (values (length a) (length b)))
  (define u (for*/sum ([x (in-list a)] [y (in-list b)]) (cond [(> x y) 1] [(= x y) 1/2] [else 0])))
  (define all (append a b))
  (define ties (for/sum ([g (in-list (group-by values all))]) (- (expt (length g) 3) (length g))))
  (define total (+ n m))
  (define variance (* (/ (* n m) 12) (- (+ total 1) (/ ties (* total (- total 1))))))
  (cond
    [(<= variance 0) 1.0]
    [else
     (define z (/ (max 0 (- (abs (- u (/ (* n m) 2))) 1/2)) (sqrt variance)))
     (normal-tail-both (exact->inexact z))]))
;; Twice the upper tail of the normal distribution (Abramowitz and Stegun 7.1.26)
(define (normal-tail-both z)
  (define x (/ z (sqrt 2)))
  (define t (/ 1 (+ 1 (* 0.3275911 x))))
  (* (exp (- (* x x)))
     (* t (+ 0.254829592 (* t (+ -0.284496736 (* t (+ 1.421413741 (* t (+ -1.453152027 (* t 1.061405429)))))))))))

;; -> the change, when it is larger than the noise, or #f
(define (real-change row)
  (define-values (before after again) (values (third row) (fourth row) (fifth row)))
  (define d (change after (append before again)))
  (define noise (abs (change again before)))
  (and (>= (abs d) 0.05) (> (abs d) (* 2 noise)) (< (p-value after (append before again)) 0.01) d))

;; ---------------------------------------- tables

(define (percent d) (format "~a~a%" (if (positive? d) "+" "") (real->decimal-string (* 100.0 d) 1)))
(define (number n) (cond [(>= (abs n) 100) (number->string (exact-round n))] [else (real->decimal-string n (if (>= n 10) 1 2))]))

(define (test-cell fix)
  (define tests (hash-ref fix 'tests))
  (define ran (filter (lambda (t) (symbol? (second t))) tests))
  (define (having r) (filter (lambda (t) (eq? r (second t))) ran))
  (string-join
   (append
    (cond
      [(hash-ref fix 'left-out? #f) '("left out, not in `all-patches`")]
      [(null? tests) '()]
      [(null? ran) '()]
      [(= (length ran) (length (having 'fixed))) '("fails before, passes after")]
      [else '()])
    (for/list ([t (having 'fails-after)]) (format "**~a FAILS with the fix**" (first t)))
    (for/list ([t (having 'passes-before)]) (format "**~a passes without the fix too**" (first t)))
    (for/list ([t tests] #:when (string? (second t))) (format "~a not run: ~a" (first t) (second t))))
   "; "))
(define (rows fix) (append* (for/list ([t (hash-ref fix 'timings)] #:when (list? (second t))) (second t))))
(define (timing-cell fix)
  (define all (rows fix))
  (define changed (filter real-change all))
  (cond
    [(hash-ref fix 'left-out? #f) ""]
    [(null? (hash-ref fix 'timings)) "not timed"]
    [(findf (lambda (t) (string? (second t))) (hash-ref fix 'timings)) => (lambda (t) (format "**~a**" (second t)))]
    [(null? all) "**no timings came out**"]
    [(null? changed) (format "no change in ~a timings" (length all))]
    [else (format "~a of ~a timings changed: ~a" (length changed) (length all)
                  (string-join (for/list ([r changed]) (format "~a ~a" (first r) (percent (real-change r)))) ", "))]))

(define (key fix) (or (hash-ref fix 'number) +inf.0))
(define all-fixes (sort (remove-duplicates (append-map (lambda (s) (hash-ref s 'fixes)) systems) #:key key) < #:key key))
(define (title fix) (string-append (if (hash-ref fix 'number) (format "~a: " (hash-ref fix 'number)) "") (hash-ref fix 'name)))
(define (find system fix) (findf (lambda (f) (equal? (key f) (key fix))) (hash-ref system 'fixes)))

(printf "## Every fix, before and after\n\n| Fix | Before |~a\n|---|---|~a\n"
        (string-append* (for/list ([s systems]) (format " ~a |" (hash-ref s 'system))))
        (string-append* (for/list ([s systems]) "---|")))
(for ([fix all-fixes])
  (printf "| ~a | ~a |~a\n" (title fix) (if (eq? 'plain (hash-ref fix 'before)) "Racket 9.4" "main")
          (string-append*
           (for/list ([s systems])
             (define f (find s fix))
             (format " ~a |" (if f (string-join (filter non-empty-string? (list (test-cell f) (timing-cell f))) ". Speed: ") "no result"))))))
(printf "\n## Every timing\n\nMedians. \"Same build\" is the difference between two sets of runs of the build before. Bold: larger than the noise.\n")
(for ([fix (remove-duplicates all-fixes #:key (lambda (f) (list (hash-ref f 'before) (map first (hash-ref f 'timings)))))]
      #:unless (null? (hash-ref fix 'timings)))
  (printf "\n### ~a\n\n| Timing | System | Before | After | Change | Same build |\n|---|---|---|---|---|---|\n"
          (string-join (map first (hash-ref fix 'timings)) ", "))
  (define names (remove-duplicates (append* (for*/list ([s systems] [f (in-value (find s fix))] #:when f) (map first (rows f))))))
  (for* ([name names] [s systems] [f (in-value (find s fix))] #:when f [r (in-value (assoc name (rows f)))] #:when r)
    (define base (append (third r) (fifth r)))
    (define d (percent (change (fourth r) base)))
    (printf "| ~a, ~a | ~a | ~a | ~a | ~a | ~a |\n" name (second r) (hash-ref s 'system)
            (number (median base)) (number (median (fourth r)))
            (if (real-change r) (format "**~a**" d) d) (percent (change (fifth r) (third r))))))

(exit (if (for*/and ([s systems] [f (hash-ref s 'fixes)] [t (hash-ref f 'tests)]) (or (string? (second t)) (eq? 'fixed (second t)))) 0 1))
