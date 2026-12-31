#lang racket/base
;; Measures what the patch for issue 127 changed: unpacking of a .plt archive. For before-after.rkt.
(require file/gzip net/base64 racket/file racket/port setup/unpack)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (quotient n 10))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(define dir (make-temporary-file "bench127~a" 'directory))
(define plt (build-path dir "a.plt"))
(let ([o (open-output-bytes)] [z (open-output-bytes)])
  (display "PLT" o)
  (write '(lambda (request failure)
            (case request
              [(name) "x"] [(unpacker) 'mzscheme] [(requires) '()] [(conflicts) '()]
              [(plt-relative?) #f] [(plt-home-relative?) #f] [else (failure)])) o)
  (write '(unit (import main-collects-parent-dir mzuntar) (export) (mzuntar void) (quote ())) o)
  (write-string "dir (\"sub\") " o)
  (for ([i 200]) (fprintf o "~s ~s 1000 *~a" 'file-replace (list "sub" (format "f~a" i)) (make-string 1000 #\a)))
  (gzip-through-ports (open-input-bytes (get-output-bytes o)) z #f 0)
  (call-with-output-file plt (lambda (p) (base64-encode-stream (open-input-bytes (get-output-bytes z)) p))))
(define target (build-path dir "t"))
(make-directory* target)
(measure "unpack 200 files of 1,000 bytes" 10
         (parameterize ([current-output-port (open-output-nowhere)]) (unpack plt target void (lambda () target))))
(measure "read 200 files with fold-plt-archive" 20
         (fold-plt-archive plt (lambda (c a) a) (lambda (s i a) a) (lambda (d a) a)
                           (lambda (f i k a) (copy-port i (open-output-nowhere)) a) 0))
(delete-directory/files dir)
