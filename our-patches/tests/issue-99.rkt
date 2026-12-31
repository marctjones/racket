#lang racket/base
;; Issue 99: copy-file never returned when it could not set the permissions of the destination.
;; A second Racket copies to a file that can be written, and whose permissions this user can't set.
(require racket/port racket/file compiler/find-exe racket/runtime-path "check.rkt")
(define-runtime-path here ".")
(define dest (if (file-exists? "/proc/self/comm") "/proc/self/comm" "/dev/null"))
(define (child src)
  (printf "~a\n" (with-handlers ([exn:fail:filesystem? (lambda (e) "caught")])
                   (copy-file src dest #t #:permissions #o666) ; what /dev/null has already
                   "copied"))
  (flush-output)
  (sleep 0.05) ; switches threads
  (copy-file src (string-append src "2") #t)
  (printf "goes on\n"))
(define (parent)
  (define dir (make-temporary-file "issue99~a" 'directory))
  (define src (path->string (build-path dir "src")))
  (display-to-file "data" src)
  (define-values (sp out in err)
    (subprocess #f #f 'stdout (find-exe) (path->complete-path "issue-99.rkt" here) src))
  (define reader (let ([o (open-output-string)]) (cons (thread (lambda () (copy-port out o))) o)))
  (define ended? (sync/timeout 30 sp))
  (unless ended? (subprocess-kill sp #t))
  (thread-wait (car reader))
  (define got (get-output-string (cdr reader)))
  (check "copy-file returns" ended?)
  (if (regexp-match? #rx"copied" got)
      (printf "skip: this user may set permissions of ~a\n" dest)
      (check "the failure is an exception" (regexp-match? #rx"caught" got)))
  (check (format "the process goes on: ~s" got) (regexp-match? #rx"goes on" got))
  (check-equal "copies after that" (and (file-exists? (string-append src "2")) (file->string (string-append src "2"))) "data")
  (delete-directory/files dir))
(cond
  [(eq? 'windows (system-type)) (printf "skip on Windows\n")]
  [(= 1 (vector-length (current-command-line-arguments))) (child (vector-ref (current-command-line-arguments) 0))]
  [else (parent) (finish)])
