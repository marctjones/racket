#lang racket/base
;; The memory, in bytes, that this process holds from the operating system, after a garbage collection
(require ffi/unsafe)
(provide native-memory)
(define os (system-type 'os))
(define buf (malloc 512 'raw))
(define info
  (case os
    [(windows)
     (define k32 (ffi-lib "kernel32"))
     (define self ((get-ffi-obj "GetCurrentProcess" k32 (_fun -> _intptr))))
     (define get (get-ffi-obj "K32GetProcessMemoryInfo" k32 (_fun _intptr _pointer _uint32 -> _bool)))
     ;; the last field, PrivateUsage
     (lambda () (ptr-set! buf _uint32 80) (get self buf 80) (ptr-ref buf _size 9))]
    [(macosx)
     (define pid ((get-ffi-obj "getpid" #f (_fun -> _int))))
     (define get (get-ffi-obj "proc_pid_rusage" #f (_fun _int _int _pointer -> _int)))
     ;; ri_phys_footprint
     (lambda () (get pid 0 buf) (ptr-ref buf _uint64 9))]
    [else
     ;; resident pages that aren't shared
     (lambda ()
       (define l (call-with-input-file "/proc/self/statm" read-line))
       (define m (regexp-match #rx"^[0-9]+ ([0-9]+) ([0-9]+)" l))
       (* 4096 (- (string->number (cadr m)) (string->number (caddr m)))))]))
(define (native-memory)
  (for ([_ 3]) (collect-garbage) (sleep 0.05))
  (info))
