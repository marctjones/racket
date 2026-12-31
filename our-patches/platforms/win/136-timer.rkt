#lang racket/base
;; 136: does each short sleep leave a request for a fast timer behind? timeEndPeriod(n) answers 0 only if such a request is open.
(require ffi/unsafe)
(define mm (ffi-lib "winmm")) (define end (get-ffi-obj "timeEndPeriod" mm (_fun _uint -> _uint))) (define begin* (get-ffi-obj "timeBeginPeriod" mm (_fun _uint -> _uint)))
(define nt (get-ffi-obj "NtQueryTimerResolution" (ffi-lib "ntdll") (_fun (a : (_ptr o _uint32)) (b : (_ptr o _uint32)) (c : (_ptr o _uint32)) -> _int -> c)))
(define (drain n) (let loop ([k 0]) (if (and (< k 100000) (zero? (end n))) (loop (add1 k)) k)))
(printf "timer now ~a (100 ns units)\nbefore, open requests:" (nt)) (for ([n '(1 2 3 4 5 6 7 8)]) (printf " ~a:~a" n (drain n)))
(begin* 5) (printf "\ncheck of the method, after one timeBeginPeriod(5): ~a, then ~a\n" (drain 5) (drain 5))
(for ([ms '(1 4 8 12 16 20 28 40)])
  (for ([_ 50]) (sleep (/ ms 1000.0)))
  (printf "50 sleeps of ~a ms: timer ~a, open requests" ms (nt)) (for ([n '(1 2 3 4 5 6 7 8)]) (printf " ~a:~a" n (drain n))) (newline))
