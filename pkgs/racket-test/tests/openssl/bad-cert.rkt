#lang racket/base
;; A system's certificate store can hold a certificate that OpenSSL can't parse.
;; It must be possible to skip it, and it must leave no error behind.
(require openssl/private/add-cert
         openssl/libcrypto
         ffi/unsafe
         rackunit)

(define ERR_peek_error (get-ffi-obj "ERR_peek_error" libcrypto (_fun -> _ulong)))

(check-false (d2i_X509 #"not a certificate"))
(check-equal? (ERR_peek_error) 0)
