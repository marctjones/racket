#lang racket/base
;; General measurements of one build of Racket, for compare.rkt: racket programs.rkt <group>
;; Prints lines "<name><tab><number><tab><unit>", less is better. The programs are the same files for every
;; build; the libraries they use are the build's own. Works from Racket 8.10 on.
(require racket/list racket/string racket/system racket/port racket/runtime-path racket/file)
(define-runtime-path here ".")

(define (report name value unit) (printf "~a\t~a\t~a\n" name value unit) (flush-output))
(define (ms thunk)
  (define t (current-inexact-milliseconds))
  (thunk)
  (- (current-inexact-milliseconds) t))
(define-syntax-rule (measure name body ...)
  (begin (collect-garbage)
         (report name (ms (lambda () body ... (void))) "ms")))

(define self (let ([p (find-system-path 'exec-file)]) (or (find-executable-path p) p)))
;; the highest amount of memory this process had, in KB: from Linux, or else what Racket counts itself
(define (peak-kb)
  (cond
    [(file-exists? "/proc/self/status")
     (string->number (cadr (regexp-match #rx"VmHWM:[ \t]*([0-9]+)" (call-with-input-file "/proc/self/status" port->string))))]
    [else (quotient (current-memory-use 'peak) 1024)]))
(define peak-code
  (string-append
   "(let ([f \"/proc/self/status\"]) (display (if (file-exists? f)"
   " (cadr (regexp-match #rx\"VmHWM:[ \t]*([0-9]+)\" (call-with-input-file f (lambda (i) (read-bytes 4000 i)))))"
   " (quotient (current-memory-use 'peak) 1024))))"))
(define (run-self . args)
  (define o (open-output-string))
  (unless (parameterize ([current-output-port o] [current-input-port (open-input-string "")]) (apply system* self args))
    (error 'programs "failed: ~s" args))
  (get-output-string o))
(define (mean-ms n thunk) (/ (ms (lambda () (for ([i n]) (thunk)))) n))

;; ---------------------------------------- starting and loading, each the mean of several starts
(define (gui?) (with-handlers ([void (lambda (e) #f)]) (and (collection-file-path "gui.rkt" "racket" #:fail (lambda (s) #f)) (getenv "SPEED_GUI") #t)))
(define (start)
  (report "start: racket -n" (mean-ms 5 (lambda () (run-self "-n"))) "ms")
  (define libs (append '("racket/base" "racket" "racket/contract" "syntax/parse") (if (gui?) '("racket/gui/base") '())))
  (for ([lib libs])
    (report (string-append "start: " lib) (mean-ms 4 (lambda () (run-self "-l" lib))) "ms")
    (report (string-append "peak memory: " lib)
            (string->number (let ([l (run-self "-l" "racket/base" "-l" lib "-e" peak-code)])
                              (car (regexp-match #rx"[0-9]+" l)))) "KB")))

;; ---------------------------------------- compiling: the same programs in every build, made here
;; -> the size of the compiled code in bytes
(define (compile-module m)
  (parameterize ([current-namespace (make-base-namespace)])
    (define c (compile (namespace-syntax-introduce (datum->syntax #f m))))
    (define o (open-output-bytes))
    (write c o)
    (bytes-length (get-output-bytes o))))
(define (numbered base i) (string->symbol (format "~a~a" base i)))
(define (repeat n make) (append* (for/list ([i n]) (make i))))
(define modules
  (hash
   "plain functions"
   `(module plain racket/base
      ,@(repeat 150 (lambda (i)
          `((define (,(numbered 'f i) l n)
              (let loop ([l l] [n n] [acc '()])
                (cond [(null? l) (reverse acc)]
                      [(and (pair? (car l)) (> n ,i)) (loop (cdr l) (- n 1) (cons (vector n (caar l) ,i) acc))]
                      [(string? (car l)) (loop (cdr l) (+ n (string-length (car l))) (cons (string-append (car l) "x") acc))]
                      [else (loop (cdr l) (* 2 n) (cons (list (car l) n) acc))])))
            (define (,(numbered 'g i) x y #:scale [s 1.5])
              (for/fold ([sum 0.0]) ([a (in-vector x)] [b (in-list y)]) (+ sum (* s a b))))))))
   "contracts"
   `(module contracts racket/base
      (require racket/contract)
      (provide (contract-out ,@(for/list ([i 60])
                                 `[,(numbered 'f i) (->* ((listof string?) (or/c #f exact-nonnegative-integer?)) (#:key symbol?) (vectorof any/c))])))
      ,@(repeat 60 (lambda (i) `((define (,(numbered 'f i) l n #:key [k 'a]) (vector l n k ,i))))))
   "classes"
   `(module classes racket/base
      (require racket/class)
      ,@(repeat 25 (lambda (i)
          `((define ,(numbered 'c% i)
              (class object%
                (init-field [a 1] [b 2])
                (field [count 0])
                (define/public (area) (* a b))
                (define/public (grow! n) (set! a (+ a n)) (set! count (add1 count)) this)
                (define/private (inner-sum) (+ a b count ,i))
                (define/public (sum) (inner-sum))
                (super-new)))))))
   "match"
   `(module matches racket/base
      (require racket/match)
      ,@(repeat 25 (lambda (i)
          `((define (,(numbered 'f i) e)
              (match e
                [(list 'lambda (list (? symbol? args) ...) body ...) (list args body)]
                [`(if ,a ,b ,c) (list a b c)]
                [`(let ([,xs ,es] ...) ,body) (cons xs (cons es body))]
                [(cons (? number? n) rest) (+ n ,i)]
                [(vector a b _ ...) (cons b a)]
                [(hash-table ('x x) (_ _) ...) x]
                [_ #f]))))))
   "syntax-parse macros"
   `(module macros racket/base
      (require (for-syntax racket/base syntax/parse))
      ,@(repeat 20 (lambda (i)
          `((define-syntax (,(numbered 'my-let i) stx)
              (syntax-parse stx
                [(_ ([x:id e:expr] ...) (~optional (~seq #:when w:expr)) body:expr ...+)
                 #'(let ([x e] ...) body ...)]
                [(_ name:id ([x:id e:expr] ...) body:expr ...+)
                 #'(letrec ([name (lambda (x ...) body ...)]) (name e ...))]))
            (define ,(numbered 'v i) (,(numbered 'my-let i) ([a 1] [b 2]) (+ a b)))))))))
(define (compiling)
  (for ([name '("plain functions" "contracts" "classes" "match" "syntax-parse macros")])
    (define m (hash-ref modules name))
    (define size (compile-module m)) ; and loads what it needs
    (measure (string-append "compile: " name) (compile-module m))
    (report (string-append "compiled size: " name) (/ size 1024.0) "KB"))
  (report "peak memory: compiling" (peak-kb) "KB"))

;; ---------------------------------------- Racket's own benchmark programs (pkgs/racket-benchmarks)
(define benchmarks (or (getenv "SPEED_BENCHMARKS") (build-path here 'up 'up "pkgs/racket-benchmarks/tests/racket/benchmarks")))
(define classic-names
  '("collatz-q" "cpstak" "ctak" "deriv" "earley" "fft" "graphs" "kanren" "lattice2" "mazefun"
    "nboyer" "nfa" "nqueens" "nucleic2" "paraffins" "puzzle" "sboyer" "takr"))
(define (classic)
  (for ([name classic-names])
    (collect-garbage)
    (define o (open-output-string))
    (parameterize ([current-output-port o] [current-directory (current-directory)])
      (dynamic-require (simplify-path (path->complete-path (build-path benchmarks "common" (string-append name ".rkt")))) #f))
    (define times (regexp-match* #rx"real time: ([0-9]+)" (get-output-string o) #:match-select cadr))
    (report (string-append "classic: " name) (apply + (map string->number times)) "ms"))
  (report "peak memory: classic programs" (peak-kb) "KB"))

(define shootout-programs
  '(("ackermann" "10") ("ary" "20000") ("binarytrees" "15") ("chameneos" "20000") ("cheapconcurrency" "200") ("except" "400000")
    ("fannkuch-redux" "9") ("fibo" "34") ("hash" "300000") ("hash2" "100") ("heapsort" "300000")
    ("mandelbrot" "300") ("matrix" "700") ("nbody" "600000") ("nsieve" "8") ("pidigits" "700")
    ("spectralnorm" "500") ("strcat" "3000000")))
(define (shootout)
  (for ([p shootout-programs])
    (define file (simplify-path (path->complete-path (build-path benchmarks "shootout" (string-append (car p) ".rkt")))))
    (collect-garbage)
    (define t
      (parameterize ([current-output-port (open-output-nowhere)]
                     [current-command-line-arguments (vector (cadr p))])
        (ms (lambda () (dynamic-require file #f)))))
    (report (string-append "shootout: " (car p)) t "ms"))
  (report "peak memory: shootout programs" (peak-kb) "KB"))

;; ---------------------------------------- what our patches changed: the timing of each fix (../fixes)
(define (changed)
  (define fixes (build-path here 'up "fixes"))
  (define scratch (make-temporary-file "changed~a" 'directory))
  (define seen (make-hash)) ; fixes can share a timing
  (for* ([f (sort (map path->string (directory-list fixes)) < #:key (lambda (f) (string->number (car (or (regexp-match #rx"[0-9]+" f) '("0"))))))]
         #:when (regexp-match? #rx"^issue-[0-9]+[.]rktd$" f)
         [fix (in-value (call-with-input-file (build-path fixes f) read))]
         #:unless (hash-ref (hash-ref fix 'not-on (hash)) (system-type) #f)
         [timing (hash-ref fix 'timings)]
         #:when (regexp-match? #rx"[.]rkt$" (car timing))
         #:unless (hash-ref seen timing #f))
    (hash-set! seen timing #t)
    (define number (cadr (regexp-match #rx"([0-9]+)" f)))
    (define o (open-output-string))
    (define e (open-output-string))
    (define started (current-inexact-milliseconds))
    (define ok?
      (parameterize ([current-output-port o] [current-error-port e] [current-input-port (open-input-string "")])
        (apply system* self (path->string (simplify-path (path->complete-path (build-path here 'up (car timing)))))
               (for/list ([a (cdr timing)]) (if (eq? a 'scratch) (path->string (make-temporary-file "s~a" 'directory scratch)) (format "~a" a))))))
    (when (getenv "SPEED_SHOW") (eprintf "~a ~a ms ~a\n" f (- (current-inexact-milliseconds) started) ok?))
    ;; a timing that needs something this build doesn't have, or that hits the fault, is left out
    (when ok?
      (for* ([line (string-split (get-output-string o) "\n")] [parts (in-value (string-split line "\t"))]
             #:when (= 3 (length parts)))
        (report (format "issue ~a: ~a" number (car parts)) (string->number (cadr parts)) (caddr parts)))))
  (delete-directory/files scratch))

;; ---------------------------------------- compiles the programs themselves, without running them
(define (prepare)
  (define compile-zo (dynamic-require 'compiler/cm 'managed-compile-zo))
  (define (go f) (compile-zo (simplify-path (path->complete-path f))))
  (go (build-path here "programs.rkt"))
  (go (build-path here "library.rkt"))
  (for ([name classic-names]) (go (build-path benchmarks "common" (string-append name ".rkt"))))
  (for ([p shootout-programs]) (go (build-path benchmarks "shootout" (string-append (car p) ".rkt")))))

;; ----------------------------------------
(module+ main
  (define group (vector-ref (current-command-line-arguments) 0))
  (case group
    [("prepare") (prepare)]
    [("start") (start)]
    [("compile") (compiling)]
    [("classic") (classic)]
    [("shootout") (shootout)]
    [("changed") (changed)]
    [else (dynamic-require (build-path here (string-append group ".rkt")) #f)]))
