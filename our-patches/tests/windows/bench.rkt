#lang racket/base
;; Times what our Windows patches touch, on whichever Racket runs this file. Needs only what an unpatched Racket has.
;; Prints a line `(name value unit)` for each, or for one that this Racket can't do `(name #f reason)`.
;; bench.rkt runs everything; the other end of a connection is a process of its own. `bench.rkt close` takes longer over two
;; of them, for differences that are too small to see otherwise; run it by turns with each Racket.
;; `bench.rkt connections` and `bench.rkt files` are the short ones for ../../fixes/all-fixes.rkt, in the format it asks for.
(require racket/tcp racket/list racket/file racket/port compiler/find-exe)

(define windows? (eq? 'windows (system-type)))
(define here (path->complete-path (find-system-path 'run-file)))
(define now current-inexact-milliseconds)
(define (show name v unit)
  (writeln (list name (if (real? v) (/ (round (* 10.0 v)) 10.0) v) unit))
  (flush-output))
(define (median l) (list-ref (sort l <) (quotient (length l) 2)))
(define-syntax-rule (time-ms e ...) (let ([start (now)]) e ... (- (now) start)))

(define trips 2000)
(define chunk (make-bytes 65536 65))
(define chunks 1600) ; 100 MB

(define (dynamic lib id) (with-handlers ([exn:fail? (lambda (x) #f)]) (dynamic-require lib id)))
(define sockets? (dynamic 'racket/unix-socket 'unix-socket-available?))
(define pipes? (dynamic 'racket/named-pipe 'named-pipe-available?))

;; Another process of this Racket, which finds the same libraries
(define (run-racket err . args)
  (apply subprocess #f #f err (find-exe)
         (append (append-map (lambda (d) (list "-S" (path->string d))) (current-library-collection-paths))
                 args)))

;; ----------------------------------------
;; The client: sends lines and waits for each answer, and then sends or takes a lot

(define (client kind where trips)
  (define-values (in out)
    (case kind
      [("tcp") (tcp-connect "127.0.0.1" (string->number where))]
      [("unix") ((dynamic 'racket/unix-socket 'unix-socket-connect) (string->path where))]
      [("pipe") ((dynamic 'racket/named-pipe 'named-pipe-connect) where)]))
  (define (trip)
    (write-bytes #"hello\n" out)
    (flush-output out)
    (read-bytes 6 in))
  (for ([_ (in-range 200)]) (trip))
  (define us (/ (* 1000 (time-ms (for ([_ (in-range trips)]) (trip)))) trips))
  (write-bytes #"bulk!\n" out)
  (define ms (time-ms (for ([_ (in-range chunks)]) (write-bytes chunk out))
                      (flush-output out)
                      (read-bytes 1 in)))
  (writeln (list us (/ (/ (* chunks (bytes-length chunk)) 1e6) (/ ms 1000))))
  (flush-output)
  (close-output-port out)
  (close-input-port in))

(define (serve in out)
  (let loop ()
    (define line (read-bytes 6 in))
    (cond
      [(equal? line #"bulk!\n")
       (define buffer (make-bytes 65536))
       (let more ([n (* chunks (bytes-length chunk))])
         (unless (zero? n) (more (- n (read-bytes-avail! buffer in)))))
       (write-bytes #"." out)
       (flush-output out)]
      [else (write-bytes line out) (flush-output out) (loop)])))

;; median of three clients, each a process
(define (measure name kind where accept #:trips [trips trips])
  (define results
    (for/list ([_ (in-range 3)])
      (define-values (sp o i e)
        (run-racket (current-error-port) here "client" kind where (number->string trips)))
      (define-values (in out) (accept))
      (serve in out)
      (begin0 (read o)
              (subprocess-wait sp)
              (close-input-port in)
              (close-output-port out)
              (close-input-port o)
              (close-output-port i))))
  (show (string-append name ", a line there and back") (median (map first results)) 'us)
  (show (string-append name ", bulk") (median (map second results)) 'MB/s))

(define (cpu-ms-per-second)
  (define start (current-process-milliseconds))
  (sleep 2)
  (/ (- (current-process-milliseconds) start) 2))

(define (time-opens f n)
  (show "open a file for both directions, and close"
        (median (for/list ([_ (in-range 5)])
                  (/ (* 1000 (time-ms (for ([_ (in-range n)])
                                        (define-values (in out) (open-input-output-file f #:exists 'update))
                                        (close-input-port in)
                                        (close-output-port out))))
                     n)))
        'us))

(define (print-timing name v unit) (printf "~a\t~a\t~a\n" name v unit))
(define (run-connections)
  (define l (tcp-listen 0 100 #t "127.0.0.1"))
  (define-values (_h port _h2 _p2) (tcp-addresses l #t))
  (define (one n)
    (define-values (sp o i e) (run-racket (current-error-port) here "client" "tcp" (number->string port) "10000"))
    (define-values (in out) (tcp-accept l))
    (serve in out)
    (print-timing (format "a line there and back, beside ~a idle connections" n) (first (read o)) "us")
    (subprocess-wait sp))
  (one 0)
  (define idle
    (for/list ([_ (in-range 50)])
      (define-values (ci co) (tcp-connect "127.0.0.1" port))
      (define-values (si so) (tcp-accept l))
      (list (thread (lambda () (read-byte si))) ci co so)))
  (sleep 0.2)
  (one (length idle)))

(define (run-files)
  (define f (make-temporary-file))
  (define n 5000)
  (print-timing "open a file for both directions, and close"
                (/ (* 1000 (time-ms (for ([_ (in-range n)])
                                      (define-values (in out) (open-input-output-file f #:exists 'update))
                                      (close-input-port in)
                                      (close-output-port out))))
                   n)
                "us")
  (delete-file f))

(define (run-close)
  (define l (tcp-listen 0 4 #t "127.0.0.1"))
  (define-values (_h port _h2 _p2) (tcp-addresses l #t))
  (measure "TCP" "tcp" (number->string port) (lambda () (tcp-accept l)) #:trips 20000)
  (define f (make-temporary-file))
  (time-opens f 5000)
  (delete-file f))

(define (run)
  (writeln (list 'racket (version) (system-type 'vm) (system-type)))
  (define l (tcp-listen 0 400 #t "127.0.0.1"))
  (define-values (_h port _h2 _p2) (tcp-addresses l #t))
  (define idle '())
  (for ([n '(0 20 60 100 300)])
    (for ([_ (in-range (- n (length idle)))])
      (define-values (ci co) (tcp-connect "127.0.0.1" port))
      (define-values (si so) (tcp-accept l))
      (define t (thread (lambda () (read-byte si))))
      (set! idle (cons (list ci co si so t) idle)))
    (sleep 0.3)
    (show (format "~a idle connections, processor" n) (cpu-ms-per-second) 'ms/s)
    (measure (format "TCP beside ~a idle" n) "tcp" (number->string port) (lambda () (tcp-accept l))))
  (for ([x idle])
    (kill-thread (fifth x))
    (close-input-port (first x)) (close-output-port (second x))
    (close-input-port (third x)) (close-output-port (fourth x)))

  ;; Subprocess pipes, and files, go through the code that now looks for overlapped handles
  (let-values ([(sp o i e) (run-racket (current-error-port) here "echo")])
    (define (trip) (write-bytes #"hello\n" i) (flush-output i) (read-bytes 6 o))
    (for ([_ (in-range 200)]) (trip))
    (show "subprocess, a line there and back" (/ (* 1000 (time-ms (for ([_ (in-range trips)]) (trip)))) trips) 'us)
    (close-output-port i)
    (subprocess-wait sp)
    (close-input-port o))
  (define f (make-temporary-file))
  (time-opens f 500)
  (show "write a file"
        (median (for/list ([_ (in-range 5)])
                  (/ 104.9 (/ (time-ms (call-with-output-file f #:exists 'truncate
                                         (lambda (out) (for ([_ (in-range chunks)]) (write-bytes chunk out)))))
                              1000))))
        'MB/s)
  (delete-file f)

  (cond
    [sockets?
     (define path (build-path (find-system-path 'temp-dir) (format "rkt-bench-~a" (current-milliseconds))))
     (define ul ((dynamic 'racket/unix-socket 'unix-socket-listen) path))
     (measure "Unix domain socket" "unix" (path->string path)
              (lambda () ((dynamic 'racket/unix-socket 'unix-socket-accept) ul)))
     ((dynamic 'racket/unix-socket 'unix-socket-close-listener) ul)
     (delete-file path)]
    [else (show "Unix domain socket" #f "not available")])
  (cond
    [pipes?
     (define pl ((dynamic 'racket/named-pipe 'named-pipe-listen) "rkt-bench"))
     (measure "named pipe" "pipe" "rkt-bench"
              (lambda () ((dynamic 'racket/named-pipe 'named-pipe-accept) pl)))]
    [else (show "named pipe" #f "not available")]))

(let ([args (vector->list (current-command-line-arguments))])
  (cond
    [(null? args) (run) (exit 0)]
    [(equal? (car args) "client") (client (cadr args) (caddr args) (string->number (cadddr args)))]
    [(equal? (car args) "close") (run-close) (exit 0)]
    [(equal? (car args) "connections") (run-connections) (exit 0)]
    [(equal? (car args) "files") (run-files) (exit 0)]
    [(equal? (car args) "echo")
     (let loop ()
       (define line (read-bytes 6))
       (unless (eof-object? line) (write-bytes line) (flush-output) (loop)))]))
