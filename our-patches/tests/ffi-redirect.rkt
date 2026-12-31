#lang racket/base
;; Test for PLT_FFI_LIB_REDIRECT, and for a missing absolute path that is looked for by its base name
;; when the variable lists a folder.
;; Run by run.sh:  racket ffi-redirect.rkt <mode>
(require ffi/unsafe)
(define mode (vector-ref (current-command-line-arguments) 0))
(define gone "/nonexistent/Zz.framework/Zz")
(define (stub? name)
  (with-handlers ([exn:fail? (lambda (_) #f)])
    (= 42 ((get-ffi-obj "our_patches_stub" (ffi-lib name) (_fun -> _int))))))
(define ok?
  (case mode
    [("none" "library-folder") (not (stub? gone))]
    [("dirs" "library-folder-on") (stub? gone)]
    [("map") (and (stub? "libnothere") (stub? gone))]
    [("existing") (stub? "libm")]
    [else (error "unknown mode" mode)]))
(printf "~a ffi-lib: ~a\n" (if ok? "ok  " "FAIL") mode)
(exit (if ok? 0 1))
