#lang racket/base
;; Loading the system's certificates must not lose the memory of each certificate.
;; That needs functions of the system on Windows and macOS.
(require openssl
         ffi/unsafe
         rackunit)

(define private-memory
  (let ([buf (malloc 512 'raw)])
    (case (system-type)
      [(windows)
       (define kernel32 (ffi-lib "kernel32"))
       (define self ((get-ffi-obj "GetCurrentProcess" kernel32 (_fun -> _intptr))))
       (define get-info (get-ffi-obj "K32GetProcessMemoryInfo" kernel32
                                     (_fun _intptr _pointer _uint32 -> _bool)))
       (define size (+ 8 (* 9 (ctype-sizeof _size)))) ; PROCESS_MEMORY_COUNTERS_EX
       (lambda ()
         (get-info self buf size)
         (ptr-ref (ptr-add buf 8) _size 8))]
      [(macosx)
       (define pid ((get-ffi-obj "getpid" #f (_fun -> _int))))
       (define get-info (get-ffi-obj "proc_pid_rusage" #f (_fun _int _int _pointer -> _int)))
       (lambda ()
         (get-info pid 0 buf)
         (ptr-ref buf _uint64 9))] ; ri_phys_footprint
      [else #f])))

(define (load-certificates n)
  (for ([_ (in-range n)])
    (ssl-load-default-verify-sources! (ssl-make-client-context 'auto))
    (collect-garbage)))

(when private-memory
  (load-certificates 40)
  (define before (private-memory))
  (define n 40)
  (load-certificates n)
  ;; The certificates take 900 KB on macOS and more on Windows
  (check-true (< (quotient (- (private-memory) before) n) 300000)))
