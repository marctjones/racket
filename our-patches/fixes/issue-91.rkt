#lang racket/base
;; Issue 91: a certificate that OpenSSL refuses. See issue-91.md. With the argument `speed`, it measures for all-fixes.rkt.
(require "common.rkt" racket/runtime-path racket/file net/base64 openssl openssl/private/add-cert openssl/libcrypto ffi/unsafe)
(define-runtime-path here "issue-91.rkt")
(define-runtime-path cacert.pem "../../pkgs/racket-test/tests/openssl/cacert.pem")

(define der
  (base64-decode (cadr (regexp-match #rx#"-----BEGIN CERTIFICATE-----(.*?)-----END" (file->bytes cacert.pem)))))

(define (refused)
  (define peek (get-ffi-obj "ERR_peek_error" libcrypto (_fun -> _ulong)))
  (write (list (d2i_X509 #"not a certificate") (peek))))

(define free (get-ffi-obj "X509_free" libcrypto (_fun _pointer -> _void)))

;; A key of an unknown kind (1 at the end is RSA) is not decoded, so that OpenSSL reads the certificate four times as fast
(define fast-der
  (let ([oid (lambda (last) (bytes #x2a #x86 #x48 #x86 #xf7 #x0d 1 1 last))])
    (regexp-replace* (byte-regexp (regexp-quote (oid 1))) der (oid #x7f))))

;; A valid certificate for 10 s, while garbage collections in another thread move its bytes and put others in their place
(define black-box (let ([v #f]) (lambda (x) (set! v x))))
(define (moved)
  (define keep #f)
  (define end (+ (current-inexact-milliseconds) 10000))
  (void (thread (lambda ()
                  (let loop ()
                    (collect-garbage 'minor)
                    (set! keep (for/list ([_ 200]) (make-bytes 1500 0)))
                    (sleep)
                    (loop)))))
  (let loop ([n 0] [refused 0])
    (cond
      [(< (current-inexact-milliseconds) end)
       (for ([_ (in-range (random 100))]) (black-box _)) ; so that Racket switches threads at any point below
       (define x (with-handlers ([exn:fail? (lambda (x) #f)]) (d2i_X509 (bytes-copy fast-der))))
       (when x (free x))
       (loop (add1 n) (if x refused (add1 refused)))]
      [else (printf "~a of ~a refused" refused n)])))

(define (speed)
  (define (us)
    (/ 1e6 (per-second 4000 (lambda ()
                               (define x (with-handlers ([exn:fail? (lambda (x) #f)]) (d2i_X509 der)))
                               (when x (free x))))))
  (us)
  (define l (sort (for/list ([_ 9]) (us)) <))
  (printf "reading one certificate\t~a\tus\n" (list-ref l 4))
  ;; plain 9.4 crashed here once, on macOS; the other build is still to be timed then
  (with-handlers ([exn:fail? (lambda (e) (eprintf "loading the system's certificates failed: ~a\n" (exn-message e)))])
    (context)))

;; All that `ssl-connect` with checks needs before it can connect. On Windows and macOS it reads the system's certificates.
(define (context)
  (define start (current-inexact-milliseconds))
  (define (go) (ssl-load-default-verify-sources! (ssl-make-client-context 'auto)))
  (go)
  (define first-ms (- (current-inexact-milliseconds) start))
  (define l (sort (for/list ([_ 9]) (/ 1000.0 (per-second 1 go))) <))
  (printf "loading the system's certificates, first time\t~a\tms\n" first-ms)
  (printf "loading the system's certificates, again\t~a\tms\n" (list-ref l 4)))

(case-or-main here (list (cons "refused" refused) (cons "moved" moved) (cons "speed" speed))
  (lambda (run)
    (define r (run "refused"))
    (check "a refused certificate gives #f and leaves no error" (equal? r "(#f 0)") r)
    (define m (run "moved" 60))
    (check "a valid certificate is accepted, whatever the garbage collector does" (regexp-match? #rx"^0 of" m) m)))
