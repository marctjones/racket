;; Test for the pbchunk part of the Chez Scheme patch. Runs in a Chez Scheme for portable bytecode (pb.sh
;; builds one), in two steps with a C compiler between them:
;;   scheme --script pbchunk.ss convert <dir>   compiles the program below and turns it into C chunks
;;   runner --script pbchunk.ss run <dir>       runs the converted programs, in a Chez Scheme that has the chunks
(define mode (car (command-line-arguments)))
(define dir (cadr (command-line-arguments)))
(define (file n) (string-append dir "/" n))
(define failures 0)
(define (check what thunk)
  (let ([ok? (guard (c [#t (display-condition c) (newline) #f]) (thunk))])
    (unless ok? (set! failures (+ failures 1)))
    (printf "~a pbchunk: ~a\n" (if ok? "ok  " "FAIL") what)))

;; The program: loops, floating point, calls through variables, a deep recursion, and outside values.
;; It has 4 code objects or more, which PBCHUNK_FROM and PBCHUNK_TO count.
(define (program outside)
  `(lambda (n)
     (define (tak x y z)
       (if (not (< y x)) z (tak (tak (- x 1) y z) (tak (- y 1) z x) (tak (- z 1) x y))))
     (define (collatz n k) (cond [(= n 1) k] [(even? n) (collatz (quotient n 2) (+ k 1))] [else (collatz (+ (* 3 n) 1) (+ k 1))]))
     (define (deep n) (if (= n 0) 0 (+ 1 (deep (- n 1)))))
     (define (fl n) (let loop ([i 0] [x 0.5]) (if (= i n) x (loop (+ i 1) (* 3.7 x (- 1.0 x))))))
     (define v (make-vector n 0))
     (let loop ([i 0]) (when (< i n) (vector-set! v i (collatz (+ i 1) 0)) (loop (+ i 1))))
     (list ',(vector-ref outside 0) (tak 12 8 4) (apply + (vector->list v)) (deep 20000) (fl 1000)
           (map (lambda (x) (cons x ',(vector-ref outside 1))) '(1 2 3)) ',(vector-ref outside 0))))
(define (expected outside n)
  (parameterize ([current-eval interpret]) ((interpret (program outside)) n)))

;; name, outside values?, PBCHUNK_FROM, PBCHUNK_TO
(define cases '(("whole" #f #f #f) ("outside" #t #f #f)
                ("from" #f "2" #f) ("to" #f #f "2") ("range" #t "1" "3") ("none" #t "0" "0")))
(define no-outside (vector 'plain "text"))
(define (set-env name v) (putenv name (or v "")))
(define (count-chunks name)
  (call-with-input-file (file (string-append name ".c"))
    (lambda (p)
      (let loop ([n 0])
        (let ([l (get-line p)])
          (cond [(eof-object? l) n]
                [(and (> (string-length l) 18) (string=? (substring l 0 18) "static uptr chunk_")) (loop (+ n 1))]
                [else (loop n)]))))))

(define (convert)
  (let loop ([cases cases] [index 0] [names '()])
    (cond
      [(null? cases)
       (call-with-output-file (file "register.c")
         (lambda (o)
           (for-each (lambda (n) (fprintf o "extern void register_~a();\n" n)) names)
           (fprintf o "void register_all() {\n")
           (for-each (lambda (n) (fprintf o "  register_~a();\n" n)) names)
           (fprintf o "}\n"))
         'truncate)]
      [else
       (let* ([c (car cases)] [name (car c)] [outside (vector (box 'first) (box 'second))]
              [in (file (string-append name ".fasl"))])
         (call-with-port (open-file-output-port in (file-options no-fail))
           (lambda (p)
             (if (cadr c)
                 (compile-to-port (list (program outside)) p #f #f #f (machine-type) #f
                                  (lambda (v) (or (eq? v (vector-ref outside 0)) (eq? v (vector-ref outside 1)))) 'omit-rtds)
                 (compile-to-port (list (program no-outside)) p))))
         (set-env "PBCHUNK_EXTERNALS" (if (cadr c) "2" "0"))
         (set-env "PBCHUNK_FROM" (caddr c))
         (set-env "PBCHUNK_TO" (cadddr c))
         (let ([next (pbchunk-convert-file in (file (string-append name "-chunked.fasl"))
                                           (list (file (string-append name ".c")))
                                           (list (string-append "register_" name)) index)])
           (loop (cdr cases) next (cons name names))))]))
  ;; what the environment variables select
  (let ([whole (count-chunks "whole")] [outside (count-chunks "outside")])
    (printf "chunks:~{ ~a~}\n" (map (lambda (c) (format "~a ~a" (car c) (count-chunks (car c)))) cases))
    (check "the program has several chunks" (lambda () (> whole 3)))
    (check "outside values don't change how many" (lambda () (= whole outside)))
    (check "FROM and TO split the chunks, none lost and none twice"
      (lambda () (= whole (+ (count-chunks "from") (count-chunks "to")))))
    (check "an empty range gives no chunks" (lambda () (= 0 (count-chunks "none"))))
    (check "a range gives fewer chunks than the whole" (lambda () (< 0 (count-chunks "range") whole)))))

(define (run)
  (for-each
    (lambda (c)
      (check (format "\"~a\" gives the same answer as the interpreter" (car c))
        (lambda ()
          (let* ([outside (if (cadr c) (vector (box 'first) (box 'second)) no-outside)]
                 [proc (call-with-port (open-file-input-port (file (string-append (car c) "-chunked.fasl")))
                         (lambda (p) (load-compiled-from-port p (if (cadr c) outside '#()))))]
                 [r (proc 300)])
            (and (equal? r (expected outside 300))
                 (or (not (cadr c)) (and (eq? (car r) (vector-ref outside 0)) (eq? (cdar (list-ref r 5)) (vector-ref outside 1)))))))))
    cases))

(if (equal? mode "convert") (convert) (run))
(exit (if (= failures 0) 0 1))
