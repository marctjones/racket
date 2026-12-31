;; Included by the tests of the performance fixes
(define failures 0)
(define (check what ok?)
  (unless ok?
    (set! failures (add1 failures))
    (printf "FAIL ~a: ~a\n" test-name what)))
(define (check-equal what got expected)
  (unless (equal? got expected)
    (set! failures (add1 failures))
    (printf "FAIL ~a: ~a\n  got      ~.s\n  expected ~.s\n" test-name what got expected)))
;; Limits on time are 20 times or more above what the patched build needs
(define-syntax-rule (check-time what limit-ms body)
  (let ([t (current-process-milliseconds)])
    body
    (let ([ms (- (current-process-milliseconds) t)])
      (check (format "~a took ~a ms, limit ~a ms" what ms limit-ms) (<= ms limit-ms)))))
(define (memory-in-use)
  (for ([i 3]) (collect-garbage))
  (current-memory-use))
;; `(op i)` must not keep memory; the first round fills caches
(define (check-no-growth what n op)
  (for ([i (in-range n)]) (op i))
  (define before (memory-in-use))
  (for ([i (in-range n (* 2 n))]) (op i))
  (define per-call (/ (- (memory-in-use) before) n))
  (check (format "~a keeps ~a bytes per call" what (real->decimal-string per-call 0)) (< per-call 60)))
(define (finish)
  (when (zero? failures) (printf "ok ~a\n" test-name))
  (exit (if (zero? failures) 0 1)))
