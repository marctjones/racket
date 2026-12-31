#lang racket/base
;; 42: ffi-lib runs a library from the current directory. Exits with 1 where the fault is there.
;;   racket issue-42.rkt          the tests
;;   racket issue-42.rkt speed    microseconds per call
;; The planted library is a copy of one that the system or Racket has.
(require ffi/unsafe racket/file racket/port racket/system setup/dirs "common.rkt")

(define suffix (system-type 'so-suffix))
(define a-library
  (for*/first ([dir (append '("/lib/x86_64-linux-gnu" "/lib/aarch64-linux-gnu" "/lib64" "/usr/lib") (get-lib-search-dirs))]
               #:when (directory-exists? dir)
               [f (directory-list dir)]
               #:when (regexp-match? #rx"^(libm[.]so[.]6|libcrypto.*[.]dylib|libeay32.*[.]dll|libcrypto.*[.]dll|sqlite3[.]dll)$" (path->string f)))
    (build-path dir f)))
(define dir (make-temporary-file "issue-42-~a" 'directory))
(define (plant name) (copy-file a-library (build-path dir (bytes->path (bytes-append (string->bytes/utf-8 name) suffix)))))
(define racket-exe
  (let ([p (find-system-path 'exec-file)])
    (if (let-values ([(base name dir?) (split-path p)]) (path? base)) (path->complete-path p) (find-executable-path p))))
;; the libraries that ffi-lib says it loaded, in a Racket of its own that starts in dir
(define (loaded . args)
  (define log (open-output-string))
  (parameterize ([current-directory dir] [current-error-port log] [current-output-port log])
    (apply system* racket-exe "-W" "none debug@ffi-lib" args))
  (for/list ([l (regexp-split #rx"\n" (get-output-string log))] #:when (regexp-match? #rx"loaded" l)) l))

(define (tests)
  (cond
    [(not a-library) (report "skipped" "no library to copy")]
    [else
     (for ([n '("planted42" "libobj")]) (plant n))
     (define (try name) (loaded "-l" "racket/base" "-l" "ffi/unsafe" "-e" (format "(void (ffi-lib ~s #:fail void))" name)))
     (check "a name alone doesn't load a file from the current directory" (null? (try "planted42")) (try "planted42"))
     (check "a name with a directory does" (pair? (try "./planted42")))
     (define objc (loaded "-l" "racket/base" "-l" "ffi/unsafe/objc"))
     (check "ffi/unsafe/objc doesn't load libobj from the current directory"
            (not (ormap (lambda (l) (regexp-match? #rx"libobj[.]" l)) objc)) objc)])
  (delete-directory/files dir)
  (exit status))

(define (speed)
  (delete-directory/files dir)
  (define (time-of what name)
    (define n 3000)
    (define t (current-inexact-milliseconds))
    (for ([_ n]) (ffi-lib name #:fail void))
    (report what (round1 (/ (* 1000 (- (current-inexact-milliseconds) t)) n))))
  (for ([_ 9])
    (time-of "a library that is missing, microseconds" "no-such-library-42")
    (when a-library (time-of "a library that is there, microseconds" a-library))))

(if (equal? (current-command-line-arguments) #("speed")) (speed) (tests))
