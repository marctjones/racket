#lang racket/base
;; Measures Racket as a whole, to compare `all-patches` with plain Racket. For before-after.rkt.
(require racket/list racket/system racket/runtime-path json)
(define-runtime-path shootout "../../pkgs/racket-benchmarks/tests/racket/benchmarks/shootout")

(define (ms thunk)
  (collect-garbage)
  (define t (current-inexact-milliseconds))
  (thunk)
  (- (current-inexact-milliseconds) t))
(define (report name value [unit "ms"]) (printf "~a\t~a\t~a\n" name value unit))
(define-syntax-rule (measure name body ...) (report name (ms (lambda () body ...))))

;; start-up, each the mean of 5
(define racket (find-executable-path (find-system-path 'exec-file) #f))
(define (start . args)
  (/ (ms (lambda () (for ([i 5]) (unless (apply system* racket args) (error "start failed" args))))) 5))
(report "start, racket/base" (start "-l" "racket/base"))
(report "start, racket" (start "-l" "racket"))

;; programs from the Computer Language Benchmarks Game, as Racket has them
(define (program file . args)
  (define path (build-path shootout file))
  (define ns (make-base-namespace))
  (parameterize ([current-namespace ns]
                 [current-output-port (let-values ([(i o) (make-pipe)]) o)])
    (namespace-require 'racket/base)
    ((current-module-name-resolver) `(file ,(path->string path)) #f #f #t) ; compile outside the timing
    (report* file (lambda ()
                    (parameterize ([current-command-line-arguments (list->vector args)])
                      (dynamic-require path #f))))))
(define real-out (current-output-port))
(define (report* file thunk)
  (define t (ms thunk))
  (parameterize ([current-output-port real-out]) (report file t)))
(program "nbody.rkt" "1000000")
(program "binarytrees.rkt" "17")
(program "spectralnorm.rkt" "1000")
(program "fannkuch-redux.rkt" "10")

;; what programs do most
(define words (for/list ([i (in-range 200000)]) (string-append "word" (number->string (modulo (* i 7919) 50021)))))
(measure "count words in a hash"
  (for/fold ([h (hash)]) ([w (in-list words)]) (hash-update h w add1 0)))
(measure "sort strings" (sort words string<?))
(define text (apply string-append (add-between (take words 60000) "\n")))
(measure "read lines" (for ([i 5]) (for ([l (in-lines (open-input-string text))]) l)))
(measure "regexp-match*" (for ([i 3]) (regexp-match* #px"[0-9]+$" text)))
(define js (jsexpr->string (for/list ([i 20000]) (hasheq 'id i 'name "abc" 'tags '(1 2 3)))))
(measure "read JSON" (string->jsexpr js))
(define-values (in out) (make-pipe 4096))
(measure "copy through a pipe between threads"
  (define t (thread (lambda () (for ([i 20000]) (write-bytes (make-bytes 1000 65) out)))))
  (for ([i 20000]) (read-bytes 1000 in))
  (thread-wait t))
(report "memory in use" (quotient (begin (collect-garbage) (current-memory-use)) 1024) "KB")
