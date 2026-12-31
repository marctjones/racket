#lang racket/base
;; The functions of `racket/file` that can lose or expose a file without an error
(require racket/file
         "../check.rkt")

(define windows? (eq? 'windows (system-type)))
(define top (make-temporary-file "fs~a" 'directory))
(define (at . names) (apply build-path top names))
(define (mode p) (number->string (file-or-directory-permissions p 'bits) 8))

(unless windows?
  ;; replacing a file keeps who may read and run it
  (for ([name '("private" "script")] [bits (list #o600 #o755)])
    (display-to-file "old" (at name))
    (file-or-directory-permissions (at name) bits)
    (call-with-atomic-output-file (at name) (lambda (o p) (write-string "new" o)))
    (check-equal (format "call-with-atomic-output-file keeps mode ~a" (number->string bits 8))
                 (mode (at name)) (number->string bits 8))))

;; a failure part way leaves the old content and no temporary file
(make-directory (at "atomic"))
(display-to-file "old" (at "atomic" "f"))
(with-handlers ([exn:fail? void])
  (call-with-atomic-output-file (at "atomic" "f")
    (lambda (o p) (write-string "half" o) (error "stop"))))
(check-equal "a failed write leaves the old content" (file->string (at "atomic" "f")) "old")
(check-equal "and no temporary file" (map path->string (directory-list (at "atomic"))) '("f"))

(unless windows?
  (make-directory (at "src"))
  (display-to-file "x" (at "src" "x"))
  (make-file-or-directory-link "x" (at "src" "l"))
  (file-or-directory-permissions (at "src") #o700)
  (copy-directory/files (at "src") (at "dst") #:preserve-links? #t)
  (check-equal "copy-directory/files copies a relative link as it is"
               (path->string (resolve-path (at "dst" "l"))) "x")
  (check-equal "copy-directory/files keeps a private folder private" (mode (at "dst")) "700")

  ;; deleting a tree never goes through a link out of it
  (make-directory (at "outside"))
  (display-to-file "keep" (at "outside" "keep"))
  (make-directory (at "tree"))
  (make-file-or-directory-link (at "outside") (at "tree" "to-folder"))
  (make-file-or-directory-link (at "outside" "keep") (at "tree" "to-file"))
  (delete-directory/files (at "tree"))
  (check "delete-directory/files leaves what links point to" (file-exists? (at "outside" "keep"))))

;; one writer at a time, between threads and between places
(define counter (at "count"))
(display-to-file "0" counter)
(define (add-one)
  (call-with-file-lock/timeout
   counter 'exclusive
   (lambda ()
     (define n (string->number (file->string counter)))
     (sleep 0)
     (display-to-file (number->string (add1 n)) counter #:exists 'truncate))
   (lambda () (add-one))
   #:max-delay 0.05))
(for-each thread-wait (for/list ([i 8]) (thread (lambda () (for ([j 25]) (add-one))))))
(check-equal "call-with-file-lock/timeout: no update is lost between threads" (file->string counter) "200")

(define prefs (at "prefs"))
(for-each thread-wait
          (for/list ([i 8])
            (thread (lambda ()
                      (let again ()
                        (let ([busy? #f])
                          (put-preferences (list (string->symbol (format "k~a" i))) (list i)
                                           (lambda (f) (set! busy? #t)) prefs)
                          (when busy? (sleep 0.01) (again))))))))
(check-equal "put-preferences: every writer's value is there"
             (for/list ([i 8]) (get-preference (string->symbol (format "k~a" i)) (lambda () #f) 'timestamp prefs))
             (for/list ([i 8]) i))

(delete-directory/files top)
(finish)
