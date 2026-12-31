#lang racket/base
(require ffi/unsafe
         ffi/unsafe/define
         ffi/unsafe/alloc
         ffi/unsafe/atomic
         "../libssl.rkt"
         "../libcrypto.rkt")
(provide (protect-out
          (except-out (all-defined-out)
                      define-crypto
                      define-ssl
                      ERR_clear_error)))

;; -- libcrypto

(define-ffi-definer define-crypto libcrypto
  #:default-make-fail make-not-available)
(define-cpointer-type _X509*)
(define-cpointer-type _X509_STORE*)

(define-crypto ERR_clear_error (_fun -> _void))

;; FIXME: refcounting?
;; Returns #f for a certificate that OpenSSL can't parse. The errors that OpenSSL
;; then leaves in its queue are dropped, so that a later operation on a connection
;; doesn't take them for its own.
(define-crypto d2i_X509
  (_fun (buf) ::
        (_pointer = #f)
        ((_ptr i _pointer) = buf)
        (_int32 = (bytes-length buf))
        -> _X509*/null)
  #:wrap (lambda (d2i_X509)
           (lambda (buf)
             (start-atomic)
             (begin0
               (or (d2i_X509 buf)
                   (begin (ERR_clear_error) #f))
               (end-atomic)))))

(define-crypto X509_STORE_add_cert
  (_fun _X509_STORE* _X509* -> _int))

;; -- libssl

(define-ffi-definer define-ssl libssl
  #:default-make-fail make-not-available)
(define _SSL_CTX* _pointer)

(define-ssl SSL_CTX_get_cert_store
  (_fun _SSL_CTX* -> _X509_STORE*))
