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

;; The result belongs to the caller, who must release it with `X509_free`.
;; Returns #f for a certificate that OpenSSL can't parse. The errors that OpenSSL
;; then leaves in its queue are dropped, so that a later operation on a connection
;; doesn't take them for its own.
(define-crypto d2i_X509
  (_fun (p len) ::
        (_pointer = #f)
        ((_ptr i _pointer) = p)
        (_int32 = len)
        -> _X509*/null)
  #:wrap (lambda (d2i_X509)
           (lambda (buf)
             ;; OpenSSL gets the address of an address, which a garbage collection
             ;; doesn't update, so the bytes must be where they are not moved
             (define len (bytes-length buf))
             (define p (malloc len 'atomic-interior))
             (memcpy p buf len)
             (start-atomic)
             (begin0
               (or (d2i_X509 p len)
                   (begin (ERR_clear_error) #f))
               (end-atomic)
               (void/reference-sink p)))))

(define-crypto X509_free
  (_fun _X509* -> _void))

;; The store takes a reference of its own, so the caller still has to release `x509`.
(define-crypto X509_STORE_add_cert
  (_fun _X509_STORE* _X509* -> _int))

;; -- libssl

(define-ffi-definer define-ssl libssl
  #:default-make-fail make-not-available)
(define _SSL_CTX* _pointer)

(define-ssl SSL_CTX_get_cert_store
  (_fun _SSL_CTX* -> _X509_STORE*))
