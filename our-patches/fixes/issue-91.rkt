#lang racket/base
;; Issue 91: a certificate that OpenSSL refuses. See issue-91.md.
(require "common.rkt" racket/runtime-path racket/file net/base64 openssl openssl/private/add-cert openssl/libcrypto ffi/unsafe)
(define-runtime-path here "issue-91.rkt")
(define-runtime-path cacert.pem "../../pkgs/racket-test/tests/openssl/cacert.pem")

(define der
  (base64-decode (cadr (regexp-match #rx#"-----BEGIN CERTIFICATE-----(.*?)-----END" (file->bytes cacert.pem)))))

(define (refused)
  (define peek (get-ffi-obj "ERR_peek_error" libcrypto (_fun -> _ulong)))
  (write (list (d2i_X509 #"not a certificate") (peek))))

(define (accepted) (write (X509*? (d2i_X509 der))))

(define (speed)
  (define free (get-ffi-obj "X509_free" libcrypto (_fun _pointer -> _void)))
  (define (us) (/ 1e6 (per-second 20000 (lambda () (free (d2i_X509 der))))))
  (us)
  (define l (sort (for/list ([_ 9]) (us)) <))
  (printf "~a us for a certificate (median of 9; ~a to ~a)" (round1 (list-ref l 4)) (round1 (car l)) (round1 (list-ref l 8))))

;; All that `ssl-connect` with checks needs before it can connect. On Windows and macOS it reads the system's certificates.
(define (context)
  (define start (current-inexact-milliseconds))
  (define (go) (ssl-load-default-verify-sources! (ssl-make-client-context 'auto)))
  (go)
  (define first-ms (- (current-inexact-milliseconds) start))
  (define l (sort (for/list ([_ 9]) (/ 1000.0 (per-second 1 go))) <))
  (printf "~a ms, then ~a ms (median of 9)" (round1 first-ms) (round1 (list-ref l 4))))

(case-or-main here (list (cons "refused" refused) (cons "accepted" accepted) (cons "speed" speed) (cons "context" context))
  (lambda (run)
    (define r (run "refused"))
    (check "a refused certificate gives #f and leaves no error" (equal? r "(#f 0)") r)
    (define a (run "accepted"))
    (check "a good certificate is accepted" (equal? a "#t") a)
    (report "speed" (run "speed" 60))
    (report "loading the system's certificates" (run "context" 60))))
