#lang racket/base
;; 450: on Windows and macOS, the system's own search takes a library from the current directory. Exits with 1 where the fault is there.
;;   racket issue-450.rkt          the tests
;;   racket issue-450.rkt speed    microseconds per call
;; The planted library is a copy of one that the system or Racket has.
(require ffi/unsafe racket/file racket/list racket/system setup/dirs "common.rkt")

(define suffix (bytes->string/latin-1 (system-type 'so-suffix)))
(define os (system-type))
(define libraries
  (for*/list ([dir (append '("/lib/x86_64-linux-gnu" "/lib/aarch64-linux-gnu" "/lib64") (get-lib-search-dirs))]
              #:when (directory-exists? dir)
              [f (directory-list dir)]
              #:when (regexp-match? (case os [(windows) #rx"[.]dll$"] [(macosx) #rx"[.]dylib$"] [else #rx"^libm[.]so[.]6$"]) (path->string f)))
    (path->complete-path (build-path dir f))))
;; one that loads by itself
(define a-library (for/first ([l (in-list libraries)] #:when (ffi-lib l #:fail (lambda () #f))) l))
(define racket-exe
  (let ([p (find-system-path 'exec-file)])
    (if (let-values ([(base name dir?) (split-path p)]) (path? base)) (path->complete-path p) (find-executable-path p))))
(define (plant dir name) (copy-file a-library (build-path dir (string-append name suffix))))
;; the value of e in a Racket of its own that starts in dir
(define (value-of dir e)
  (define out (open-output-string))
  (parameterize ([current-directory dir] [current-output-port out] [current-error-port out])
    (system* racket-exe "-l" "racket/base" "-l" "ffi/unsafe" "-e" (format "(write ~s)" e)))
  (get-output-string out))
(define (loads? dir name) (equal? "#t" (value-of dir `(and (ffi-lib ,name #:fail (lambda () #f)) #t))))
(define path-variable (case os [(windows) "PATH"] [(macosx) "DYLD_FALLBACK_LIBRARY_PATH"] [else "LD_LIBRARY_PATH"]))

(define (tests)
  (cond
    [(not a-library) (report "skipped" "no library to copy")]
    [else
     (define here (make-temporary-file "issue-450-~a" 'directory))
     (define elsewhere (make-temporary-file "issue-450-~a" 'directory))
     (define empty-dir (make-temporary-file "issue-450-~a" 'directory))
     (report "the planted library is a copy of" a-library)
     (plant here "planted450") (plant elsewhere "elsewhere450") (plant here "elsewhere450")
     (check "a name alone doesn't load a file from the current directory" (not (loads? here "planted450")))
     (check "nor does a name with its suffix" (not (loads? here (string-append "planted450" suffix))))
     (check "a name with a directory does" (loads? here "./planted450"))
     (define old (getenv path-variable))
     (putenv path-variable (string-append (path->string elsewhere) (if old (string-append (if (eq? os 'windows) ";" ":") old) "")))
     (check (format "a name alone is found through ~a" path-variable) (loads? empty-dir "elsewhere450"))
     (check "also when the current directory has a file of that name" (loads? here "elsewhere450"))
     (if old (putenv path-variable old) (environment-variables-set! (current-environment-variables) (string->bytes/utf-8 path-variable) #f))
     ;; a library of the system, with another one of that name in the current directory
     (define-values (system-name function)
       (case os [(windows) (values "version" "GetFileVersionInfoW")] [(macosx) (values "libz" "zlibVersion")] [else (values #f #f)]))
     (when system-name
       (plant here system-name)
       (check (format "~a is the system's, not the one in the current directory" system-name)
              (equal? "#t" (value-of here `(and (get-ffi-obj ,function (ffi-lib ,system-name) _fpointer (lambda () #f)) #t)))))
     (when (eq? os 'macosx)
       (check "/usr/lib/libobjc is found by its full path" (loads? empty-dir "/usr/lib/libobjc"))
       (check "ffi/unsafe/objc works" (equal? "#t" (value-of empty-dir '(let ([c ((dynamic-require 'ffi/unsafe/objc 'objc_lookUpClass) "NSObject")]) (and c #t))))
              (value-of empty-dir '(let ([c ((dynamic-require 'ffi/unsafe/objc 'objc_lookUpClass) "NSObject")]) (and c #t)))))
     (for-each delete-directory/files (list here elsewhere empty-dir))])
  (exit status))

(define (speed)
  (define (time-of what name)
    (define n 1000)
    (define t (current-inexact-milliseconds))
    (for ([_ n]) (ffi-lib name #:fail void))
    (printf "~a\t~a\tus\n" what (/ (* 1000 (- (current-inexact-milliseconds) t)) n)))
  (time-of "a library that is missing" "no-such-library-450")
  (when a-library (time-of "a library that is there" a-library)))

(if (equal? (current-command-line-arguments) #("speed")) (speed) (tests))
