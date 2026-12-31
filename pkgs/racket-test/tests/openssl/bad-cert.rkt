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
