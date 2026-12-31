#lang racket/base
;; A system's certificate store can hold a certificate that OpenSSL can't parse.
;; It must be possible to skip it, and it must leave no error behind.
(require openssl/private/add-cert
         openssl/libcrypto
         ffi/unsafe
         net/base64
         racket/file
         racket/runtime-path
         rackunit)

(define-runtime-path cacert.pem "cacert.pem")
(define ERR_peek_error (get-ffi-obj "ERR_peek_error" libcrypto (_fun -> _ulong)))

(check-false (d2i_X509 #"not a certificate"))
(check-equal? (ERR_peek_error) 0)

(define good-cert
  (base64-decode
   (cadr (regexp-match #rx#"-----BEGIN CERTIFICATE-----(.*?)-----END" (file->bytes cacert.pem)))))
(check-true (X509*? (d2i_X509 good-cert)))

;; A certificate's bytes must stay in place while OpenSSL reads them, although garbage
;; collections move other bytes. A collection has to come at one short moment to show
;; a fault, so this takes many tries. A key of an unknown kind is not decoded, which
;; makes a try four times as fast.
(define unknown-key-cert
  (let ([oid (lambda (last) (bytes #x2a #x86 #x48 #x86 #xf7 #x0d 1 1 last))]) ; 1 is RSA
    (regexp-replace* (byte-regexp (regexp-quote (oid 1))) good-cert (oid #x7f))))
(check-false (equal? good-cert unknown-key-cert))
(define X509_free (get-ffi-obj "X509_free" libcrypto (_fun _X509* -> _void)))
(define garbage #f)
(define collector
  (thread (lambda ()
            (let loop ()
              (collect-garbage 'minor)
              (set! garbage (for/list ([_ 200]) (make-bytes 1500 0)))
              (sleep)
              (loop)))))
(define end (+ (current-inexact-milliseconds) 10000))
(define work #f)
(check-true
 (let loop ()
   ;; Random work, so that Racket switches threads at any point of `d2i_X509`
   (for ([i (in-range (random 100))]) (set! work i))
   (or (> (current-inexact-milliseconds) end)
       (let ([x (d2i_X509 (bytes-copy unknown-key-cert))])
         (and x
              (begin (X509_free x) (loop)))))))
(kill-thread collector)
