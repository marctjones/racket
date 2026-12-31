#lang racket/base
;; how much of coloring is repeated work: every token's style is set twice (finish-now, thaw), also when it already has it
(require racket/gui/base framework racket/class)
(define (ms) (current-inexact-monotonic-milliseconds))
(define calls 0) (define same 0) (define in 0)
(define t% (class racket:text% (super-new) (inherit find-snip) (define/override (change-style st [a 0] [b 'end] [c #t]) (define t0 (ms)) (super change-style st a b c) (set! in (+ in (- (ms) t0))) (set! calls (add1 calls)))))
(define skip% (class racket:text% (super-new) (inherit find-snip)
  (define/override (change-style st [a 0] [b 'end] [c #t])
    (define pos (box 0)) (define sn (and (number? a) (number? b) (is-a? st style<%>) (find-snip a 'after-or-none pos)))
    (if (and sn (<= b (+ (unbox pos) (send sn get-count))) (eq? st (send sn get-style))) (set! same (add1 same)) (super change-style st a b c)))))
(define (go % n) (define t (new %)) (send t insert (apply string-append (for/list ([i n]) "(define (f x) (+ x 1)) ; hi\n"))) (define t0 (ms)) (send t freeze-colorer) (define t1 (ms)) (send t thaw-colorer) (define t2 (ms)) (list (round (- t1 t0)) (round (- t2 t1))))
(void (go t% 100))
(for ([n '(1000 2000)]) (set! calls 0) (set! in 0) (printf "9.4: ~a lines: tokenize and color ~a ms; change-style: ~a calls, ~a ms\n" n (go t% n) calls (round in)) (set! same 0) (printf "skipping text that has the style already: ~a ms, ~a skipped\n" (go skip% n) same) (flush-output))
