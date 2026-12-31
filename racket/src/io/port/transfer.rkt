#lang racket/base
(require racket/fixnum
         "../host/thread.rkt")

(provide limit-transfer-end
         let-other-threads-run/transferred)

;; Other threads cannot run during a system call, so don't read or write
;; too many bytes at once. A caller that needs more bytes will try again.
(define MAX-TRANSFER-SIZE (* 4 1024 1024))

(define (limit-transfer-end start end)
  (if (fx> (fx- end start) MAX-TRANSFER-SIZE)
      (fx+ start MAX-TRANSFER-SIZE)
      end))

;; For use between transfers that are part of a larger one, and not while
;; holding a port's lock
(define (let-other-threads-run/transferred n)
  (when (n . fx>= . (* 1024 1024))
    (let-other-threads-run)))
