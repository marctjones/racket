;; Test for the strip.ss part of the Chez Scheme patch: `strip-fasl-file` on fasl data that refers to
;; external values (PBCHUNK_EXTERNALS=<n>) and to record types left out of the data.
;; Run by run.sh:  scheme --script chez-strip-externals.ss <scratch-dir>
(define dir (car (command-line-arguments)))
(define (file n) (string-append dir "/" n))
(define failures 0)
(define (check what thunk)
  (let ([ok? (guard (c [#t (display-condition c) (newline) #f]) (thunk))])
    (unless ok? (set! failures (+ failures 1)))
    (printf "~a ~a\n" (if ok? "ok  " "FAIL") what)))
(define (round-trip name v pred omit-rtds? externals)
  (let ([in (file (string-append name ".fasl"))] [out (file (string-append name "-stripped.fasl"))])
    (call-with-port (open-file-output-port in (file-options no-fail))
      (lambda (p) (fasl-write v p pred omit-rtds?)))
    (putenv "PBCHUNK_EXTERNALS" (number->string (vector-length externals)))
    (strip-fasl-file in out (fasl-strip-options))
    (putenv "PBCHUNK_EXTERNALS" "0")
    (call-with-port (open-file-input-port out)
      (lambda (p) (fasl-read p 'load externals)))))

(check "plain data still survives"
  (lambda () (equal? (round-trip "plain" '(1 "two" #(3.0)) #f #f '#()) '(1 "two" #(3.0)))))
(check "external values keep their places"
  (lambda ()
    (let* ([a (box 'a)] [b (box 'b)]
           [shared (list 'shared)]
           [r (round-trip "externals" (list a shared b shared a) (lambda (v) (or (eq? v a) (eq? v b))) #f (vector a b))])
      (and (eq? (list-ref r 0) a) (eq? (list-ref r 2) b) (eq? (list-ref r 4) a)
           (equal? (list-ref r 1) shared) (eq? (list-ref r 1) (list-ref r 3))))))
;; `compile-to-port` writes two entries, and only the second declares outside values: a reader that gives all
;; of them to each entry fails with "duplicate definition for graph element", or puts them over other values
(define (compiled name outside program)
  (let ([in (file (string-append name ".fasl"))] [out (file (string-append name "-stripped.fasl"))]
        [externals (list->vector outside)])
    (call-with-port (open-file-output-port in (file-options no-fail))
      (lambda (p)
        (compile-to-port (list program) p #f #f #f (machine-type) #f (lambda (v) (and (memq v outside) #t)) 'omit-rtds)))
    (putenv "PBCHUNK_EXTERNALS" (number->string (length outside)))
    (strip-fasl-file in out (fasl-strip-options inspector-source))
    (putenv "PBCHUNK_EXTERNALS" "0")
    (call-with-port (open-file-input-port out)
      (lambda (p) (load-compiled-from-port p externals)))))
(for-each
  (lambda (n)
    (check (format "compiled code that refers to ~a outside values" n)
      (lambda ()
        (let* ([outside (map box (iota n))]
               [f (compiled (format "compiled~a" n) outside
                    `(lambda (x) (let ([shared '(one "two")]) (list shared x ,@(map (lambda (b) `',b) outside) shared))))]
               [r (f 7)])
          (and (equal? (car r) '(one "two")) (eqv? (cadr r) 7) (eq? (car r) (list-ref r (+ n 2)))
               (andmap eq? outside (list-head (cddr r) n)))))))
  '(1 2 40))
(define-record-type point (fields x y) (nongenerative #{point our-patches-strip-test}))
(check "a record whose type was left out"
  (lambda ()
    (let ([r (round-trip "record" (list (make-point 1 2) (make-point 3 4)) #f #t '#())])
      (and (point? (car r)) (= 2 (point-y (car r))) (= 3 (point-x (cadr r)))))))
(exit (if (= failures 0) 0 1))
