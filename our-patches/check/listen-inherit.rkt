#lang racket/base
;; Independent check of the patch for issue 227 (see issue 431). Runs with the official Racket 9.4.
;; Question: once a listener is exclusive (SO_EXCLUSIVEADDRUSE), can a server listen again on its
;; port while (a) a subprocess that it started is still running, which inherits the listener's
;; handle, or (b) a connection that it accepted is still open? The sockets are made through the
;; FFI with each option, since the released Racket can't set SO_EXCLUSIVEADDRUSE itself.
(require ffi/unsafe racket/tcp compiler/find-exe)

(define ws2 (ffi-lib "ws2_32"))
(define-syntax-rule (def name type) (define name (get-ffi-obj 'name ws2 type)))
(def socket (_fun _int _int _int -> _intptr))
(def setsockopt (_fun _intptr _int _int _pointer _int -> _int))
(def bind (_fun _intptr _pointer _int -> _int))
(def listen (_fun _intptr _int -> _int))
(def accept (_fun _intptr _pointer _pointer -> _intptr))
(def closesocket (_fun _intptr -> _int))
(def getsockname (_fun _intptr _pointer (len : (_ptr io _int)) -> _int))
(def WSAGetLastError (_fun -> _int))

;; makes Racket start Winsock
(tcp-close (tcp-listen 0 1 #f "127.0.0.1"))

(define (sockaddr host port)
  (bytes-append (bytes 2 0 (quotient port 256) (remainder port 256))
                (apply bytes host) (make-bytes 8 0)))

(define (make-listener option host port)
  (define s (socket 2 1 6))
  (define one (malloc 4 'raw))
  (ptr-set! one _int 1)
  (case option
    [(reuse) (setsockopt s #xffff 4 one 4)]
    [(exclusive) (setsockopt s #xffff -5 one 4)]
    [else (void)])
  (free one)
  (cond
    [(and (zero? (bind s (sockaddr host port) 16)) (zero? (listen s 5))) s]
    [else (define e (WSAGetLastError)) (closesocket s) (list 'error e)]))

(define (port-of s)
  (define b (make-bytes 16 0))
  (getsockname s b 16)
  (+ (* 256 (bytes-ref b 2)) (bytes-ref b 3)))

(define (sleeper)
  (define-values (sp o i e) (subprocess #f #f #f (find-exe) "-n" "-e" "(sleep 15)"))
  (sleep 1.5)
  (lambda () (subprocess-kill sp #t) (subprocess-wait sp)
    (close-input-port o) (close-output-port i) (close-input-port e)))

(for* ([option '(none reuse exclusive)]
       [host '((127 0 0 1) (0 0 0 0))]
       [held-by '(nothing subprocess accepted-connection)])
  (define s (make-listener option host 0))
  (define port (port-of s))
  (define release
    (case held-by
      [(nothing) void]
      [(subprocess) (sleeper)]
      [(accepted-connection)
       (define-values (ci co) (tcp-connect "127.0.0.1" port))
       (define a (accept s #f #f))
       (lambda () (closesocket a) (close-input-port ci) (close-output-port co))]))
  (closesocket s)
  (define s2 (make-listener option host port))
  (printf "FFI  option ~a, address ~a, old listener's port still held by ~a: listening again ~a\n"
          option host held-by (if (pair? s2) (format "FAILS, error ~a" (cadr s2)) "works"))
  (flush-output)
  (unless (pair? s2) (closesocket s2))
  (release)
  ;; and after the holder is gone
  (when (pair? s2)
    (sleep 0.5)
    (define s3 (make-listener option host port))
    (printf "     after the holder is gone: ~a\n" (if (pair? s3) (format "FAILS, error ~a" (cadr s3)) "works"))
    (unless (pair? s3) (closesocket s3))))

;; The same with the released Racket's own listener, for what happens before the patch
(for* ([reuse? '(#t #f)]
       [host '("127.0.0.1" #f)])
  (define l (tcp-listen 0 5 reuse? host))
  (define port (let-values ([(a p b q) (tcp-addresses l #t)]) p))
  (define release (sleeper))
  (tcp-close l)
  (define again
    (with-handlers ([exn:fail? (lambda (x) (format "FAILS: ~a" (exn-message x)))])
      (tcp-close (tcp-listen port 5 reuse? host))
      "works"))
  (printf "9.4  tcp-listen reuse? ~a, address ~a, a subprocess still running: listening again ~a\n"
          reuse? (or host "all") again)
  (flush-output)
  (release))
