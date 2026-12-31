#lang racket/base
;; Shows each fault that our Windows patches correct, on whichever Racket runs this file. Needs only what
;; an unpatched Racket has, so that the same file runs on both.
;;
;;   racket faults.rkt faulty     succeeds if every fault shows (for an unpatched Racket)
;;   racket faults.rkt corrected  succeeds if none does
;;   racket faults.rkt <issue>    the same for the cases of one issue
;;
;; The libraries of issues 60 and 78 are found by -S, or in the checkout that RACKET_SOURCE names.
;;
;; Each case runs in a process of its own, because a fault can stop all of Racket. A case prints a list:
;; whether all is well, and what it saw.
(require ffi/unsafe ffi/unsafe/port racket/tcp racket/list compiler/find-exe)

(define limit 40) ; seconds for a case

;; Another process of this Racket, which finds the same libraries
(define (run-racket err . args)
  (apply subprocess #f #f err (find-exe)
         (append (append-map (lambda (d) (list "-S" (path->string d))) (current-library-collection-paths))
                 args)))

;; ----------------------------------------
;; The other end of a named pipe, by the system's own calls

(define k32 (and (eq? 'windows (system-type)) (ffi-lib "kernel32")))
(define-syntax-rule (define-k32 id type)
  (define id (and k32 (get-ffi-obj 'id k32 type))))

(define-k32 CreateNamedPipeW
  (_fun _string/utf-16 _uint32 _uint32 _uint32 _uint32 _uint32 _uint32 _pointer -> _intptr))
(define-k32 ReadFile (_fun _intptr _pointer _uint32 (got : (_ptr o _uint32)) (_pointer = #f) -> (ok? : _bool) -> (and ok? got)))
(define-k32 WriteFile (_fun _intptr _bytes _uint32 (put : (_ptr o _uint32)) (_pointer = #f) -> (ok? : _bool) -> (and ok? put)))
(define-k32 GetCurrentProcess (_fun -> _intptr))
(define-k32 GetProcessHandleCount (_fun _intptr (n : (_ptr o _uint32)) -> _bool -> n))

(define (handles) (GetProcessHandleCount (GetCurrentProcess)))

;; A server's end, whose buffers hold more than the cases send, so that its calls don't wait
(define (make-pipe name)
  (CreateNamedPipeW (string-append "\\\\.\\pipe\\" name) 3 0 1 65536 65536 0 #f))
(define (server-read h)
  (define bstr (malloc 100 'raw))
  (define got (ReadFile h bstr 100))
  (begin0 (and got (let ([bs (make-bytes got)]) (memcpy bs bstr got) bs))
          (free bstr)))

(define (in-time thunk [seconds 5])
  (define result 'no-answer)
  (sync/timeout seconds (thread (lambda () (set! result (thunk)))))
  result)

;; ----------------------------------------
;; Cases: (list issue name (-> (list ok? detail)))

(define cases
  (list
   ;; Issue 6
   (list 6 "pipe: write while the same side waits for input"
         (lambda ()
           (define h (make-pipe "rkt-faults"))
           (define-values (in out) (open-input-output-file "\\\\.\\pipe\\rkt-faults" #:exists 'update))
           (define line #f)
           (define reader (thread (lambda () (set! line (read-line in)))))
           (sleep 0.3)
           (define wrote (in-time (lambda () (write-bytes #"ask\n" out) (flush-output out) 'written)))
           (cond
             [(eq? wrote 'written)
              (define got (server-read h))
              (WriteFile h #"answer\n" 7)
              (sync/timeout 5 reader)
              (list (and (equal? got #"ask\n") (equal? line "answer")) (list wrote got line))]
             [else (list #f wrote)])))

   ;; Issue 12
   (list 12 "waiting for a pipe leaves its input there"
         (lambda ()
           (define-values (sp o i e) (child-that-answers))
           (define fd (unsafe-port->file-descriptor o))
           (define waiting (sync/timeout 0.5 (unsafe-fd->evt fd 'read #f)))
           (write-bytes #"go\n" i)
           (flush-output i)
           (define ready (and (sync/timeout 20 (unsafe-fd->evt fd 'read #f)) #t))
           (unsafe-fd->evt fd 'remove #f)
           (define got (in-time (lambda () (read-bytes 10 o))))
           (list (and (not waiting) ready (equal? got #"0123456789")) (list ready got))))
   (list 12 "waiting for a pipe leaves no handles behind"
         (lambda ()
           (define-values (sp o i e) (child-that-answers))
           (define fd (unsafe-port->file-descriptor o))
           (define (wait) (sync/timeout 0.001 (unsafe-fd->evt fd 'read #f)))
           (wait)
           (define before (handles))
           (for ([_ (in-range 200)]) (wait))
           (define more (- (handles) before))
           (list (< more 50) (list 'handles-after-200-waits more))))

   ;; Issue 62
   (list 62 "100 idle connections use no processor"
         (lambda ()
           (define l (tcp-listen 0 200 #t "127.0.0.1"))
           (define-values (_h port _h2 _p2) (tcp-addresses l #t))
           (define ports
             (for/list ([_ (in-range 100)])
               (define-values (ci co) (tcp-connect "127.0.0.1" port))
               (define-values (si so) (tcp-accept l))
               (thread (lambda () (read-byte ci)))
               (list co si so)))
           (sleep 0.5)
           (define start (current-process-milliseconds))
           (sleep 2)
           (define ms (quotient (- (current-process-milliseconds) start) 2))
           (list (and (< ms 200) (pair? ports)) (list 'ms-per-second ms))))))

;; Racket BC has no Windows support in these libraries
(define library-cases
  (list
   ;; Issue 78
   (list 78 "racket/unix-socket works"
         (lambda ()
           (define (get id) (dynamic-require 'racket/unix-socket id (lambda () #f)))
           (cond
             [(not (get 'unix-socket-available?)) (list #f 'not-available)]
             [else
              (define path (build-path (find-system-path 'temp-dir) (format "rkt-faults-~a" (current-milliseconds))))
              (define l ((get 'unix-socket-listen) path))
              (define-values (ci co) ((get 'unix-socket-connect) path))
              (define-values (si so) ((get 'unix-socket-accept) l))
              (write-bytes #"hi\n" co)
              (flush-output co)
              (define got (in-time (lambda () (read-line si))))
              ((get 'unix-socket-close-listener) l)
              (delete-file path)
              (list (equal? got "hi") got)])))
   ;; Issue 60
   (list 60 "racket/named-pipe serves"
         (lambda ()
           (define (get id) (dynamic-require 'racket/named-pipe id))
           (define l ((get 'named-pipe-listen) "rkt-faults-serve"))
           (define-values (ci co) ((get 'named-pipe-connect) "rkt-faults-serve"))
           (define-values (si so) ((get 'named-pipe-accept) l))
           (write-bytes #"hi\n" co)
           (flush-output co)
           (define got (in-time (lambda () (read-line si))))
           (list (equal? got "hi") got)))))

(define source (getenv "RACKET_SOURCE"))
(when source
  (for ([lib '("unix-socket-lib" "named-pipe-lib")])
    (define dir (path->complete-path (build-path source "pkgs" lib)))
    (when (directory-exists? dir)
      (current-library-collection-paths (cons dir (current-library-collection-paths))))))

(define all-cases (if (eq? 'chez-scheme (system-type 'vm)) (append cases library-cases) cases))

;; Answers ten bytes once it gets a line, and then stays until its input ends
(define (child-that-answers)
  (run-racket #f "-l" "racket/base" "-e"
              (format "~s" '(begin (void (read-line))
                                   (write-string "0123456789")
                                   (flush-output)
                                   (void (read-line))))))

;; ----------------------------------------

(define (run-case n)
  (define result
    (with-handlers ([exn:fail? (lambda (x) (list #f (car (regexp-match #rx"^[^\n]*" (exn-message x)))))])
      ((third (list-ref all-cases n)))))
  (write result)
  (flush-output)
  (exit 0))

(define (run-all expected [issue #f])
  (define here (path->complete-path (find-system-path 'run-file)))
  (printf "Racket ~a ~a, ~a\n" (version) (system-type 'vm) expected)
  (define as-expected
    (for/list ([c all-cases] [n (in-naturals)] #:when (or (not issue) (= issue (first c))))
      (define-values (sp o i e)
        (run-racket (current-error-port) here "case" (number->string n)))
      (define result
        (cond
          [(sync/timeout limit sp)
           (define r (read o))
           (if (eof-object? r) (list #f (list 'exit-code (subprocess-status sp))) r)]
          [else
           (subprocess-kill sp #t)
           (list #f (format "all of Racket hung, killed after ~a s" limit))]))
      (close-input-port o)
      (close-output-port i)
      (printf "~a  ~a: ~s\n" (if (first result) "ok   " "FAULT") (second c) (second result))
      (flush-output)
      (eq? (first result) (equal? expected "corrected"))))
  (exit (if (andmap values as-expected) 0 1)))

(let ([args (current-command-line-arguments)])
  (cond
    [(and (= 2 (vector-length args)) (equal? "case" (vector-ref args 0)))
     (run-case (string->number (vector-ref args 1)))]
    [(member (vector->list args) '(("faulty") ("corrected"))) => (lambda (m) (run-all (caar m)))]
    [(and (= 1 (vector-length args)) (string->number (vector-ref args 0)))
     => (lambda (issue) (run-all "corrected" issue))]
    [else (error "use: faults.rkt faulty | corrected | <issue>")]))
