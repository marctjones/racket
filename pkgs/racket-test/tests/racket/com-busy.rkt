#lang racket/base
(require rackunit
         ffi/unsafe
         ffi/unsafe/atomic
         ffi/unsafe/com
         ffi/winapi)

;; When a COM server is busy, a call is tried again, also in atomic mode
(when (eq? 'windows (system-type))
  (define RPC_E_CALL_REJECTED -2147418111)
  (define calls 0)
  (define keep (box null))
  (define server
    (cast (lambda ()
            (set! calls (add1 calls))
            (if (calls . <= . 2) RPC_E_CALL_REJECTED 0))
          (_fun #:abi winapi #:keep keep -> _int32)
          _pointer))
  (define call (cast server _pointer (_hfun -> server 'done)))
  (parameterize ([current-hfun-retry-delay 0.05])
    (check-equal? (call) 'done)
    (check-equal? calls 3)
    (set! calls 0)
    (check-equal? (call-as-atomic call) 'done)
    (check-equal? calls 3)))
