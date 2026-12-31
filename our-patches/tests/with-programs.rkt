#lang racket/base
;; For the tests that need environment variables, folders or a small library set up first: works on Linux,
;; macOS and Windows, where run.sh can't run.
(require compiler/find-exe racket/file racket/port racket/runtime-path racket/system)
(provide run-case finish with-scratch make-stub-library user-library-folder)
(define-runtime-path here ".")
(define failures 0)

;; Runs a test file of this folder in a Racket of its own, with these environment variables
(define (run-case file args variables)
  (define env (environment-variables-copy (current-environment-variables)))
  (for ([(name value) (in-hash variables)])
    (environment-variables-set! env (string->bytes/utf-8 name) (if (path? value) (path->bytes value) (string->bytes/utf-8 value))))
  (define ok? (parameterize ([current-environment-variables env])
                (apply system* (find-exe) (build-path here file) args)))
  (unless ok? (set! failures (add1 failures))))
(define (finish) (exit (if (zero? failures) 0 1)))

(define (with-scratch proc)
  (define dir (make-temporary-file "our-patches~a" 'directory))
  (dynamic-wind void (lambda () (proc dir)) (lambda () (delete-directory/files dir #:must-exist? #f))))

;; Makes a library with the function `our_patches_stub` in `dir`. Needs a C compiler: cc, or Microsoft's cl.
(define (make-stub-library dir)
  (define windows? (eq? 'windows (system-type)))
  (define source (build-path dir "stub.c"))
  (define library (build-path dir (if windows? "Zz.dll" "Zz")))
  (with-output-to-file source #:exists 'truncate
    (lambda () (printf "~aint our_patches_stub(void) { return 42; }\n" (if windows? "__declspec(dllexport) " ""))))
  (define compiler (or (find-executable-path (if windows? "cl.exe" "cc")) (error "no C compiler found")))
  (define out (open-output-string))
  (unless (parameterize ([current-directory dir] [current-output-port out] [current-error-port out])
            (if windows?
                (system* compiler "/nologo" "/LD" "stub.c" "/Fe:Zz.dll")
                (system* compiler "-shared" "-fPIC" "-o" library source)))
    (error (format "the C compiler failed:\n~a" (get-output-string out))))
  library)

;; Racket's library folder of the user, when PLTADDONDIR is `addon`: it is fixed when Racket starts, so ask another one
(define (user-library-folder addon)
  (define env (environment-variables-copy (current-environment-variables)))
  (environment-variables-set! env #"PLTADDONDIR" (path->bytes addon))
  (string->path
   (parameterize ([current-environment-variables env])
     (with-output-to-string
       (lambda () (system* (find-exe) "-l" "racket/base" "-l" "setup/dirs" "-e" "(display (find-user-lib-dir))"))))))
