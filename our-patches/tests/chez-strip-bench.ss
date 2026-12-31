;; Times `strip-fasl-file`, for fixes/issue-158.md. Run it with the Chez Scheme of each version, several
;; times in turn, since single runs vary by up to half:
;; Prints the median of 15 repeats, as fixes/before-after.rkt reads it.
;;   scheme --script chez-strip-bench.ss <scratch folder> <a large compiled file, such as scheme.boot>
(define a (command-line-arguments))
(define dir (car a)) (define big (cadr a))
(define (ms t) (inexact (/ (round (* 100 (+ (* 1000 (time-second t)) (/ (time-nanosecond t) 1000000)))) 100)))
(define (bench name reps thunk)
  (thunk)
  (let ([l (sort < (map (lambda (_) (collect) (let ([s (current-time 'time-monotonic)]) (thunk) (ms (time-difference (current-time 'time-monotonic) s)))) (iota reps)))])
    (printf "~a\t~a\tms\n" name (list-ref l (quotient reps 2)))))
(define out (string-append dir "/o"))
(define (strip in n) (lambda () (putenv "PBCHUNK_EXTERNALS" (number->string n)) (strip-fasl-file in out (fasl-strip-options inspector-source))))
(bench "strip, no outside values" 15 (strip big 0))
(for-each (lambda (n)
  (let ([f (string-append dir "/e")] [bs (map box (iota n))])
    (define t (make-eq-hashtable)) (for-each (lambda (b) (eq-hashtable-set! t b #t)) bs)
    (call-with-port (open-file-output-port f (file-options no-fail)) (lambda (p) (fasl-write (append bs (iota 20000)) p (lambda (v) (eq-hashtable-ref t v #f)) #f)))
    (bench (format "strip, one entry with ~a outside values" n) 15 (strip f n)))) '(10 1000 100000))
;; What compile-to-port writes: this fails without the fix.
(define outside (map box (iota 40)))
(define f (string-append dir "/c"))
(call-with-port (open-file-output-port f (file-options no-fail)) (lambda (p)
 (compile-to-port (list `(lambda (x) ,@(map (lambda (i) `(list x ,i ',(list-ref outside (modulo i 40)))) (iota 2000)) x)) p #f #f #f (machine-type) #f (lambda (v) (and (memq v outside) #t)) 'omit-rtds)))
(guard (c [#t (printf "compiled code with 40 outside values: fails\n")]) (bench "compiled code with 40 outside values" 15 (strip f 40)))
